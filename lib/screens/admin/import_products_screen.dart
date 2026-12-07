import 'dart:convert';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../models/product_model.dart';
import '../../services/auth_service.dart';
import '../../services/catalog_store.dart';
import '../../services/csv_import.dart';
import '../../services/local_image_storage.dart';
import '../../services/mock_data_service.dart';

/// Add many products at once from an Excel/CSV file or pasted spreadsheet data.
class ImportProductsScreen extends StatefulWidget {
  const ImportProductsScreen({super.key});
  @override
  State<ImportProductsScreen> createState() => _ImportProductsScreenState();
}

class _ImportProductsScreenState extends State<ImportProductsScreen> {
  CsvResult? _csv;
  String _sourceLabel = '';
  final Map<String, XFile> _photosByName = {}; // lower-case file name -> file
  final Map<String, XFile> _photosByStem = {}; // lower-case stem -> file (unique)
  final Set<String> _ambiguousStems = {};
  bool _busy = false;
  int _processedCount = 0;
  int _totalCount = 0;

  void _say(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message, style: GoogleFonts.inter()),
        backgroundColor: isError ? AppTheme.errorRed : null,
        behavior: SnackBarBehavior.floating,
      ));
  }

  Future<void> _downloadTemplate() async {
    if (kIsWeb) {
      await Clipboard.setData(const ClipboardData(text: csvSample));
      if (mounted) _say('Sample CSV copied to clipboard — paste it into Excel or Sheets');
      return;
    }
    try {
      final location = await getSaveLocation(
        suggestedName: 'varso_products_template.csv',
        acceptedTypeGroups: const [
          XTypeGroup(label: 'CSV', extensions: ['csv']),
        ],
      );
      if (location == null) return;
      final bytes = Uint8List.fromList(utf8.encode(csvSample));
      final file = XFile.fromData(
        bytes,
        mimeType: 'text/csv',
        name: 'varso_products_template.csv',
      );
      await file.saveTo(location.path);
      if (mounted) _say('Sample CSV saved');
    } catch (e) {
      debugPrint('Save template fallback to clipboard: $e');
      await Clipboard.setData(const ClipboardData(text: csvSample));
      if (mounted) _say('Sample CSV copied to clipboard — paste it into Excel or Sheets');
    }
  }

  Future<void> _chooseCsv() async {
    try {
      final file = await openFile(acceptedTypeGroups: const [
        XTypeGroup(
          label: 'CSV / Spreadsheet Text',
          extensions: ['csv', 'tsv', 'txt'],
          mimeTypes: [
            'text/csv',
            'text/comma-separated-values',
            'application/csv',
            'application/vnd.ms-excel',
            'text/tab-separated-values',
            'text/plain',
            'application/octet-stream',
          ],
          uniformTypeIdentifiers: [
            'public.comma-separated-values-text',
            'public.tab-separated-values-text',
            'public.plain-text',
            'public.text',
          ],
        ),
      ]);
      if (file == null) return;
      final text = utf8.decode(await file.readAsBytes(), allowMalformed: true);
      if (!mounted) return;
      _loadCsvText(text, file.name);
    } catch (e) {
      debugPrint('CSV pick failed: $e');
      if (mounted) _say('Could not open the file.', isError: true);
    }
  }

  Future<void> _pasteCsvDialog() async {
    final ctrl = TextEditingController();
    final pasted = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Paste CSV or Spreadsheet Rows',
            style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.w600)),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Copy rows (with headings) from Excel, Google Sheets, or WhatsApp and paste below:',
                style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textMedium),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                maxLines: 8,
                autofocus: true,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                decoration: const InputDecoration(
                  hintText: 'name,category,code,weight,material,photo\nGold Jhumka,Earrings,JH-101,22g,22K Gold,https://...',
                  filled: true,
                  fillColor: AppTheme.surfaceWhite,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryGold, foregroundColor: Colors.white),
            child: const Text('Load Rows'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (pasted == null || pasted.trim().isEmpty || !mounted) return;
    _loadCsvText(pasted, 'Pasted CSV');
  }

  void _loadCsvText(String text, String label) {
    final parsed = parseProductCsv(text);
    setState(() {
      _csv = parsed;
      _sourceLabel = label;
    });
    if (parsed.rows.isEmpty && parsed.problems.isNotEmpty) {
      _say(parsed.problems.first, isError: true);
    }
  }

  Future<void> _choosePhotos() async {
    try {
      final files = await openFiles(acceptedTypeGroups: const [
        XTypeGroup(
          label: 'Photos',
          extensions: ['jpg', 'jpeg', 'png', 'webp'],
          mimeTypes: ['image/jpeg', 'image/png', 'image/webp'],
          uniformTypeIdentifiers: ['public.image'],
        ),
      ]);
      if (!mounted || files.isEmpty) return;
      setState(() {
        for (final f in files) {
          final lower = f.name.toLowerCase();
          _photosByName[lower] = f;
          final dot = lower.lastIndexOf('.');
          final stem = dot > 0 ? lower.substring(0, dot) : lower;
          if (_photosByStem.containsKey(stem) &&
              _photosByStem[stem]?.name.toLowerCase() != lower) {
            _ambiguousStems.add(stem);
            _photosByStem.remove(stem);
          } else if (!_ambiguousStems.contains(stem)) {
            _photosByStem[stem] = f;
          }
        }
      });
    } catch (e) {
      debugPrint('Photo pick failed: $e');
      if (mounted) _say('Could not open photos.', isError: true);
    }
  }

  bool _isLink(String value) =>
      value.startsWith('http://') ||
      value.startsWith('https://') ||
      value.startsWith('data:');

  XFile? _matchLocalPhoto(String ref) {
    final clean = ref.split('/').last.split('\\').last.trim().toLowerCase();
    if (clean.isEmpty) return null;
    if (_photosByName.containsKey(clean)) return _photosByName[clean];
    final dot = clean.lastIndexOf('.');
    final stem = dot > 0 ? clean.substring(0, dot) : clean;
    return _photosByStem[stem];
  }

  /// Auto-matches local photos named `<designCode>.jpg` or `<designCode>_1.jpg`
  /// when the CSV `photo` column is left empty.
  List<XFile> _matchPhotosByDesignCode(String code) {
    final cleanCode = code.trim().toLowerCase();
    if (cleanCode.isEmpty) return const [];
    final matched = <XFile>[];
    for (final entry in _photosByName.entries) {
      final name = entry.key;
      final dot = name.lastIndexOf('.');
      final stem = dot > 0 ? name.substring(0, dot) : name;
      if (stem == cleanCode ||
          stem.startsWith('${cleanCode}_') ||
          stem.startsWith('$cleanCode-')) {
        matched.add(entry.value);
      }
    }
    return matched;
  }

  /// Photo names written in the CSV that have not been selected yet.
  Set<String> get _missing => {
        for (final row in _csv?.rows ?? const <CsvRow>[])
          for (final p in row.photos)
            if (!_isLink(p) && _matchLocalPhoto(p) == null) p,
      };

  ProductModel? _findExisting(String code, List<ProductModel> pool) {
    if (code.isEmpty) return null;
    final lower = code.toLowerCase();
    for (final p in pool) {
      if (p.designCode.toLowerCase() == lower) return p;
    }
    return null;
  }

  Future<void> _import() async {
    final rows = _csv!.rows;
    setState(() {
      _busy = true;
      _processedCount = 0;
      _totalCount = rows.length;
    });
    // Let the progress bar appear before the heavy photo work.
    await Future<void>.delayed(const Duration(milliseconds: 50));

    try {
      final store = CatalogStore.instance;
      await store.load();
      final cache = <String, String?>{};
      final products = <ProductModel>[];
      final stamp = DateTime.now().millisecondsSinceEpoch;
      var newCount = 0;
      var updatedCount = 0;

      for (var i = 0; i < rows.length; i++) {
        final row = rows[i];
        final category = await store.addCategory(row.category);
        if (category == null) throw StateError('category not saved');

        // A row with the same design code updates that product.
        final old = _findExisting(row.code, [...products, ...store.allProducts]);
        if (old == null) {
          newCount++;
        } else {
          updatedCount++;
        }

        final images = <String>[];
        if (row.photos.isNotEmpty) {
          for (final name in row.photos) {
            if (_isLink(name)) {
              images.add(name);
              continue;
            }
            final file = _matchLocalPhoto(name);
            if (file == null) continue;
            final cacheKey = file.name.toLowerCase();
            if (!cache.containsKey(cacheKey)) {
              cache[cacheKey] = await LocalImageStorage.savePhoto(
                await file.readAsBytes(),
                prefix: 'csv_$stamp',
              );
            }
            final saved = cache[cacheKey];
            if (saved != null) images.add(saved);
          }
        } else if (row.code.isNotEmpty) {
          for (final file in _matchPhotosByDesignCode(row.code)) {
            final cacheKey = file.name.toLowerCase();
            if (!cache.containsKey(cacheKey)) {
              cache[cacheKey] = await LocalImageStorage.savePhoto(
                await file.readAsBytes(),
                prefix: 'csv_$stamp',
              );
            }
            final saved = cache[cacheKey];
            if (saved != null) images.add(saved);
          }
        }

        String? subId;
        String? subName;
        if (row.subcategory.isNotEmpty) {
          final subs = MockDataService.getSubcategories(category.id);
          for (final s in subs) {
            if (s.name.toLowerCase() == row.subcategory.toLowerCase()) {
              subId = s.id;
              subName = s.name;
              break;
            }
          }
        } else if (old?.categoryId == category.id) {
          subId = old?.subcategoryId;
          subName = old?.subcategoryName;
        }

        String? keep(String value, String? previous) => value.isEmpty ? previous : value;
        final product = ProductModel(
          id: old?.id ?? 'prod_${stamp}_$i',
          name: row.name,
          designCode: row.code.isNotEmpty ? row.code : 'VRS-${stamp % 1000000}-${i + 1}',
          description: row.description.isEmpty ? (old?.description ?? '') : row.description,
          categoryId: category.id,
          categoryName: category.name,
          subcategoryId: subId,
          subcategoryName: subName,
          imageUrls: images.isEmpty ? (old?.imageUrls ?? const []) : images,
          variations: old?.variations ?? const [],
          weight: keep(row.weight, old?.weight),
          material: keep(row.material, old?.material),
          purity: keep(row.purity, old?.purity),
          isAvailable: old?.isAvailable ?? true,
          isFeatured: old?.isFeatured ?? true,
          isNewArrival: old?.isNewArrival ?? true,
          sortOrder: old?.sortOrder ?? 0,
          createdAt: old?.createdAt ?? DateTime.now(),
        );
        products.removeWhere((p) => p.id == product.id);
        products.add(product);

        if (mounted && (i % 5 == 0 || i == rows.length - 1)) {
          setState(() => _processedCount = i + 1);
          await Future<void>.delayed(Duration.zero);
        }
      }

      final ok = await store.saveProducts(products);
      if (!mounted) return;
      if (!ok) {
        _say('Could not save products to local database.', isError: true);
        return;
      }

      final summaryParts = <String>[
        if (newCount > 0) '$newCount added',
        if (updatedCount > 0) '$updatedCount updated',
      ];
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.check_circle, color: AppTheme.accentEmerald, size: 56),
          title: Text('${products.length} ${products.length == 1 ? 'product' : 'products'} imported'),
          content: Text(
            summaryParts.isEmpty
                ? 'Your catalog has been updated.'
                : '${summaryParts.join(' • ')}.\nCustomers can browse them right away.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textMedium),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryGold, foregroundColor: Colors.white),
              child: const Text('Done'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('Import failed: $e');
      if (mounted) _say('Import failed. Please check the CSV file and try again.', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!context.watch<AuthService>().isAdmin) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('Only the admin can do this.')));
    }
    final csv = _csv;
    final missing = _missing;
    final existing = CatalogStore.instance.allProducts;
    final updateCount = csv == null
        ? 0
        : csv.rows.where((r) => _findExisting(r.code, existing) != null).length;
    final addCount = csv == null ? 0 : csv.rows.length - updateCount;

    return Scaffold(
      backgroundColor: AppTheme.backgroundCream,
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceWhite,
        title: Text('Import Products (CSV)', style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.w600)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            _stepCard(
              step: '1',
              title: 'Prepare your spreadsheet',
              subtitle: 'Only "name" and "category" columns are required. Leave "photo" blank if you name your image files after the Design Code (e.g. JH-101.jpg).',
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.backgroundCream.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.primaryGold.withValues(alpha: 0.2)),
                  ),
                  child: const SelectableText(
                    csvSample,
                    style: TextStyle(fontFamily: 'monospace', fontSize: 11),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _downloadTemplate,
                    icon: const Icon(Icons.download_outlined, size: 18),
                    label: const Text('Download Sample CSV'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.primaryGold,
                      side: const BorderSide(color: AppTheme.primaryGold),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.copy, size: 18),
                    label: const Text('Copy sample'),
                    onPressed: _busy
                        ? null
                        : () async {
                            await Clipboard.setData(const ClipboardData(text: csvSample));
                            if (mounted) _say('Sample copied');
                          },
                  ),
                ]),
              ]),
            ),
            const SizedBox(height: 12),
            _stepCard(
              step: '2',
              title: 'Upload CSV or paste rows',
              subtitle: csv == null
                  ? 'Supports .csv, .tsv, Excel CSV (comma or semicolon), or pasted Google Sheets rows.'
                  : 'Loaded: $_sourceLabel',
              child: Row(children: [
                Expanded(
                  flex: 3,
                  child: _actionButton(
                    Icons.upload_file_outlined,
                    csv == null ? 'Choose CSV File' : 'Change File',
                    _chooseCsv,
                    primary: csv == null,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: _actionButton(
                    Icons.content_paste_outlined,
                    'Paste CSV',
                    _pasteCsvDialog,
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            _stepCard(
              step: '3',
              title: 'Attach local photos (optional)',
              subtitle: 'Skip this if your CSV already has https:// image URLs. Photos named <design code>.jpg auto-match automatically.',
              child: _actionButton(
                Icons.photo_library_outlined,
                _photosByName.isEmpty
                    ? 'Select Product Photos'
                    : '${_photosByName.length} local ${_photosByName.length == 1 ? 'photo' : 'photos'} selected',
                _choosePhotos,
              ),
            ),
            if (csv != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceWhite,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.primaryGold.withValues(alpha: 0.2)),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: Text(
                        'Preview (${csv.rows.length} ${csv.rows.length == 1 ? 'product' : 'products'})',
                        style: GoogleFonts.playfairDisplay(fontSize: 18, fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (addCount > 0) _pill('$addCount new', AppTheme.accentEmerald),
                    if (updateCount > 0) ...[
                      const SizedBox(width: 6),
                      _pill('$updateCount update', AppTheme.primaryGold),
                    ],
                  ]),
                  if (csv.problems.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    for (final problem in csv.problems.take(5))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(problem, style: const TextStyle(color: AppTheme.errorRed, fontSize: 12)),
                      ),
                    if (csv.problems.length > 5)
                      Text('...and ${csv.problems.length - 5} more warnings',
                          style: const TextStyle(color: AppTheme.errorRed, fontSize: 12)),
                  ],
                  if (missing.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF3CD),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Missing local photos (select in Step 3 or import without them): ${missing.take(5).join(', ')}${missing.length > 5 ? '...' : ''}',
                        style: const TextStyle(color: Color(0xFF856404), fontSize: 12),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  const Divider(height: 1),
                  for (final row in csv.rows.take(25)) _previewRow(row, existing),
                  if (csv.rows.length > 25)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('...and ${csv.rows.length - 25} more products',
                          style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textLight)),
                    ),
                ]),
              ),
            ],
            const SizedBox(height: 24),
          ]),
        ),
      ),
      bottomNavigationBar: csv == null || csv.rows.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 608),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_busy && _totalCount > 0) ...[
                          LinearProgressIndicator(
                            value: _processedCount / _totalCount,
                            color: AppTheme.primaryGold,
                            backgroundColor: AppTheme.paleGold,
                          ),
                          const SizedBox(height: 6),
                        ],
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton.icon(
                            onPressed: _busy ? null : _import,
                            icon: Icon(_busy ? Icons.hourglass_top : Icons.check_circle_outline),
                            label: Text(
                              _busy
                                  ? 'IMPORTING $_processedCount / $_totalCount...'
                                  : 'IMPORT ${csv.rows.length} ${csv.rows.length == 1 ? 'PRODUCT' : 'PRODUCTS'}',
                              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                            style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.primaryGold, foregroundColor: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _previewRow(CsvRow row, List<ProductModel> existing) {
    final isUpdate = _findExisting(row.code, existing) != null;
    final hasReadyPhoto = row.photos.any((p) => _isLink(p) || _matchLocalPhoto(p) != null) ||
        (row.photos.isEmpty && _matchPhotosByDesignCode(row.code).isNotEmpty);
    final details = [
      row.category,
      if (row.code.isNotEmpty) row.code,
      if (row.weight.isNotEmpty) row.weight,
      if (row.material.isNotEmpty) row.material,
    ].join(' • ');

    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(vertical: 2),
      leading: CircleAvatar(
        radius: 18,
        backgroundColor: (hasReadyPhoto ? AppTheme.accentEmerald : AppTheme.paleGold).withValues(alpha: 0.2),
        child: Icon(
          hasReadyPhoto ? Icons.photo_outlined : Icons.diamond_outlined,
          size: 18,
          color: hasReadyPhoto ? AppTheme.accentEmerald : AppTheme.primaryGold,
        ),
      ),
      title: Text(row.name, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600)),
      subtitle: Text(details, style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textLight)),
      trailing: _pill(isUpdate ? 'Update' : 'New', isUpdate ? AppTheme.primaryGold : AppTheme.accentEmerald),
    );
  }

  Widget _stepCard({
    required String step,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.primaryGold.withValues(alpha: 0.16)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: AppTheme.primaryGold,
            child: Text(step, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(title, style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600))),
        ]),
        const SizedBox(height: 6),
        Text(subtitle, style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textMedium, height: 1.4)),
        const SizedBox(height: 12),
        child,
      ]),
    );
  }

  Widget _actionButton(IconData icon, String label, VoidCallback onPressed, {bool primary = false}) {
    if (primary) {
      return ElevatedButton.icon(
        onPressed: _busy ? null : onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label, overflow: TextOverflow.ellipsis),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.primaryGold,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        ),
      );
    }
    return OutlinedButton.icon(
      onPressed: _busy ? null : onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppTheme.primaryGold,
        backgroundColor: AppTheme.surfaceWhite,
        side: const BorderSide(color: AppTheme.primaryGold, width: 1.5),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      ),
    );
  }

  Widget _pill(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(label,
            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
      );
}

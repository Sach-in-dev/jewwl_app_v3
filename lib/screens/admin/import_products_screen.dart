import 'dart:convert';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../models/product_model.dart';
import '../../services/auth_service.dart';
import '../../services/catalog_store.dart';
import '../../services/csv_import.dart';

/// Shrinks a photo so that many of them fit on the phone.
String? _shrink(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  var picture = img.bakeOrientation(decoded);
  if (picture.width > 900 || picture.height > 900) {
    picture = picture.width >= picture.height
        ? img.copyResize(picture, width: 900)
        : img.copyResize(picture, height: 900);
  }
  return 'data:image/jpeg;base64,${base64Encode(img.encodeJpg(picture, quality: 70))}';
}

/// Add many products at once from an Excel/CSV file.
class ImportProductsScreen extends StatefulWidget {
  const ImportProductsScreen({super.key});
  @override
  State<ImportProductsScreen> createState() => _ImportProductsScreenState();
}

class _ImportProductsScreenState extends State<ImportProductsScreen> {
  CsvResult? _csv;
  String _csvName = '';
  final Map<String, XFile> _photos = {}; // lower-case file name -> file
  bool _busy = false;

  void _say(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
  }

  Future<void> _chooseCsv() async {
    try {
      final file = await openFile(acceptedTypeGroups: const [
        XTypeGroup(
          label: 'CSV',
          extensions: ['csv'],
          mimeTypes: ['text/csv', 'text/comma-separated-values', 'application/csv', 'application/vnd.ms-excel', 'text/plain'],
          uniformTypeIdentifiers: ['public.comma-separated-values-text'],
        ),
      ]);
      if (file == null) return;
      final text = utf8.decode(await file.readAsBytes(), allowMalformed: true);
      if (!mounted) return;
      setState(() {
        _csv = parseProductCsv(text);
        _csvName = file.name;
      });
    } catch (e) {
      debugPrint('CSV pick failed: $e');
      if (mounted) _say('Could not open the file.');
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
      if (!mounted) return;
      setState(() {
        for (final f in files) {
          _photos[f.name.toLowerCase()] = f;
        }
      });
    } catch (e) {
      debugPrint('Photo pick failed: $e');
      if (mounted) _say('Could not open photos.');
    }
  }

  bool _isLink(String value) => value.startsWith('http://') || value.startsWith('https://');

  /// Photo names written in the CSV that have not been selected yet.
  Set<String> get _missing => {
        for (final row in _csv?.rows ?? const <CsvRow>[])
          for (final p in row.photos)
            if (!_isLink(p) && !_photos.containsKey(p.toLowerCase())) p,
      };

  Future<void> _import() async {
    final rows = _csv!.rows;
    setState(() => _busy = true);
    // Let the "please wait" text appear before the heavy photo work.
    await Future<void>.delayed(const Duration(milliseconds: 100));
    try {
      final store = CatalogStore.instance;
      await store.load();
      final cache = <String, String?>{};
      final products = <ProductModel>[];
      final stamp = DateTime.now().millisecondsSinceEpoch;

      for (var i = 0; i < rows.length; i++) {
        final row = rows[i];
        final category = await store.addCategory(row.category);
        if (category == null) throw StateError('category not saved');

        // A row with the same design code updates that product.
        ProductModel? old;
        for (final p in [...products, ...store.allProducts]) {
          if (row.code.isNotEmpty && p.designCode.toLowerCase() == row.code.toLowerCase()) {
            old = p;
            break;
          }
        }

        final images = <String>[];
        for (final name in row.photos) {
          if (_isLink(name)) {
            images.add(name);
            continue;
          }
          final key = name.toLowerCase();
          final file = _photos[key];
          if (file == null) continue;
          if (!cache.containsKey(key)) {
            cache[key] = await compute(_shrink, await file.readAsBytes());
          }
          final data = cache[key];
          if (data != null) images.add(data);
        }

        String? keep(String value, String? previous) => value.isEmpty ? previous : value;
        final sameCategory = old?.categoryId == category.id;
        final product = ProductModel(
          id: old?.id ?? 'prod_${stamp}_$i',
          name: row.name,
          designCode: row.code.isNotEmpty ? row.code : 'VRS-${stamp % 1000000}-${i + 1}',
          description: row.description.isEmpty ? (old?.description ?? '') : row.description,
          categoryId: category.id,
          categoryName: category.name,
          subcategoryId: sameCategory ? old?.subcategoryId : null,
          subcategoryName: sameCategory ? old?.subcategoryName : null,
          imageUrls: images.isEmpty ? (old?.imageUrls ?? const []) : images,
          variations: old?.variations ?? const [],
          weight: keep(row.weight, old?.weight),
          material: keep(row.material, old?.material),
          purity: old?.purity,
          isAvailable: old?.isAvailable ?? true,
          isFeatured: old?.isFeatured ?? true,
          isNewArrival: old?.isNewArrival ?? true,
          sortOrder: old?.sortOrder ?? 0,
          createdAt: old?.createdAt ?? DateTime.now(),
        );
        products.removeWhere((p) => p.id == product.id);
        products.add(product);
      }

      final ok = await store.saveProducts(products);
      if (!mounted) return;
      if (!ok) {
        _say('Could not save. Storage is full - try fewer photos.');
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.check_circle, color: AppTheme.accentEmerald, size: 56),
          title: Text('${products.length} ${products.length == 1 ? 'product' : 'products'} imported'),
          actionsAlignment: MainAxisAlignment.center,
          actions: [ElevatedButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done'))],
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('Import failed: $e');
      if (mounted) _say('Import failed. Please check the file and try again.');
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
    return Scaffold(
      backgroundColor: AppTheme.backgroundCream,
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceWhite,
        title: Text('Import from Excel', style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.w600)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Text('Make a list in Excel with these headings, then save it as CSV.',
                style: GoogleFonts.inter(fontSize: 14, height: 1.4)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              color: AppTheme.surfaceWhite,
              child: SelectableText(csvSample, style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('Copy example'),
                onPressed: () async {
                  await Clipboard.setData(const ClipboardData(text: csvSample));
                  if (mounted) _say('Example copied');
                },
              ),
            ),
            const Text('Only name and category are required.'),
            const SizedBox(height: 20),
            _bigButton(Icons.table_chart_outlined, csv == null ? '1. Choose CSV file' : _csvName, _chooseCsv),
            const SizedBox(height: 12),
            _bigButton(
                Icons.photo_library_outlined,
                _photos.isEmpty ? '2. Choose photos (optional)' : '${_photos.length} photos selected',
                _choosePhotos),
            if (csv != null) ...[
              const SizedBox(height: 20),
              Text('${csv.rows.length} products found',
                  style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w700)),
              for (final problem in csv.problems)
                Text(problem, style: const TextStyle(color: AppTheme.errorRed)),
              if (missing.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                      'Photos not selected yet: ${missing.take(6).join(', ')}${missing.length > 6 ? '...' : ''}',
                      style: const TextStyle(color: AppTheme.errorRed)),
                ),
              for (final row in csv.rows.take(20))
                ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(row.name),
                    subtitle: Text(row.category)),
              if (csv.rows.length > 20) Text('...and ${csv.rows.length - 20} more'),
            ],
          ]),
        ),
      ),
      bottomNavigationBar: csv == null || csv.rows.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: SizedBox(
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _busy ? null : _import,
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryGold, foregroundColor: Colors.white),
                    child: Text(_busy ? 'Please wait...' : 'IMPORT ${csv.rows.length} PRODUCTS',
                        style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _bigButton(IconData icon, String label, VoidCallback onPressed) => OutlinedButton.icon(
        onPressed: _busy ? null : onPressed,
        icon: Icon(icon),
        label: Text(label, overflow: TextOverflow.ellipsis),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppTheme.primaryGold,
          backgroundColor: AppTheme.surfaceWhite,
          side: const BorderSide(color: AppTheme.primaryGold, width: 1.5),
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
        ),
      );
}

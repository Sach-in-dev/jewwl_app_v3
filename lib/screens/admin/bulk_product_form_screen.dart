import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../models/product_model.dart';
import '../../services/auth_service.dart';
import '../../services/catalog_store.dart';
import '../../services/local_image_storage.dart';

class _BulkDraftItem {
  _BulkDraftItem({
    required this.bytes,
    required this.fileName,
    required String initialName,
    required this.autoNamed,
  })  : nameCtrl = TextEditingController(text: initialName),
        codeCtrl = TextEditingController(),
        weightCtrl = TextEditingController();

  final Uint8List bytes;
  final String fileName;
  bool autoNamed;
  final TextEditingController nameCtrl;
  final TextEditingController codeCtrl;
  final TextEditingController weightCtrl;

  void dispose() {
    nameCtrl.dispose();
    codeCtrl.dispose();
    weightCtrl.dispose();
  }
}

/// Bulk add many products at once just by picking photos from the phone gallery
/// (or snapping photos) and choosing a category — styled like Add Product.
class BulkProductFormScreen extends StatefulWidget {
  const BulkProductFormScreen({super.key});

  @override
  State<BulkProductFormScreen> createState() => _BulkProductFormScreenState();
}

class _BulkProductFormScreenState extends State<BulkProductFormScreen> {
  final List<_BulkDraftItem> _drafts = [];
  String? _categoryId;
  bool _showOnHome = true;
  bool _saving = false;
  int _savedCount = 0;
  final _defaultMaterialCtrl = TextEditingController();

  @override
  void dispose() {
    for (final d in _drafts) {
      d.dispose();
    }
    _defaultMaterialCtrl.dispose();
    super.dispose();
  }

  void _say(String message, {bool error = true}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message, style: GoogleFonts.inter(fontSize: 15)),
        backgroundColor: error ? AppTheme.errorRed : AppTheme.accentEmerald,
        behavior: SnackBarBehavior.floating,
      ));
  }

  String _selectedCategoryLabel() {
    if (_categoryId == null) return 'Heritage Design';
    for (final c in CatalogStore.instance.categories) {
      if (c.id == _categoryId) return c.name;
    }
    return 'Heritage Design';
  }

  String _cleanAutoName(String filename, int index) {
    final base = filename.split('/').last.split('\\').last;
    final dot = base.lastIndexOf('.');
    final stem = (dot > 0 ? base.substring(0, dot) : base).trim();
    final isGenericCameraName = RegExp(
      r'^(img|pxl|dsc|dcim|photo|image|screenshot|whatsapp|vid|snap|\d{6,})[_\-\s\d]*$',
      caseSensitive: false,
    ).hasMatch(stem);

    if (stem.isEmpty || isGenericCameraName) {
      return '${_selectedCategoryLabel()} ${index + 1}';
    }
    final words = stem
        .replaceAll(RegExp(r'[_\-]+'), ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
    return words.isEmpty ? '${_selectedCategoryLabel()} ${index + 1}' : words;
  }

  void _refreshAutoNames() {
    for (var i = 0; i < _drafts.length; i++) {
      if (_drafts[i].autoNamed) {
        _drafts[i].nameCtrl.text = _cleanAutoName(_drafts[i].fileName, i);
      }
    }
  }

  Future<void> _addPhotos(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final List<XFile> files;
      if (source == ImageSource.camera) {
        final shot = await picker.pickImage(
          source: source,
          maxWidth: 900,
          maxHeight: 900,
          imageQuality: 75,
        );
        files = shot == null ? [] : [shot];
      } else {
        files = await picker.pickMultiImage(
          maxWidth: 900,
          maxHeight: 900,
          imageQuality: 75,
        );
      }
      if (files.isEmpty) return;

      for (final file in files) {
        final bytes = await file.readAsBytes();
        final idx = _drafts.length;
        final auto = _cleanAutoName(file.name, idx);
        final isGeneric = auto.startsWith(_selectedCategoryLabel());
        _drafts.add(_BulkDraftItem(
          bytes: bytes,
          fileName: file.name,
          initialName: auto,
          autoNamed: isGeneric,
        ));
      }
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('Bulk photo pick failed: $e');
      if (mounted) {
        _say('Could not open photos. Please allow photo access and try again.');
      }
    }
  }

  Future<void> _newCategory() async {
    var typed = '';
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New category'),
        content: TextField(
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'For example: Anklets'),
          onChanged: (v) => typed = v,
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, typed), child: const Text('Add')),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    final category = await CatalogStore.instance.addCategory(name);
    if (!mounted) return;
    if (category == null) {
      _say('Could not add the category.');
      return;
    }
    setState(() {
      _categoryId = category.id;
      _refreshAutoNames();
    });
  }

  Future<void> _saveAll() async {
    if (_drafts.isEmpty) return _say('Please add at least one photo.');
    if (_categoryId == null) return _say('Please choose a category.');

    setState(() {
      _saving = true;
      _savedCount = 0;
    });

    try {
      final store = CatalogStore.instance;
      await store.load();
      final category = store.categories.firstWhere((c) => c.id == _categoryId);
      final now = DateTime.now();
      final stamp = now.millisecondsSinceEpoch;
      final defaultMaterial = _defaultMaterialCtrl.text.trim().isEmpty
          ? null
          : _defaultMaterialCtrl.text.trim();
      final created = <ProductModel>[];

      for (var i = 0; i < _drafts.length; i++) {
        final draft = _drafts[i];
        final imageUrl =
            await LocalImageStorage.savePhoto(draft.bytes, prefix: 'bulk_${stamp}_$i');
        if (imageUrl == null) continue;

        final rawName = draft.nameCtrl.text.trim();
        final name = rawName.isEmpty ? '${category.name} ${i + 1}' : rawName;
        final rawCode = draft.codeCtrl.text.trim();
        final code =
            rawCode.isEmpty ? 'VRS-${stamp % 1000000}-${i + 1}' : rawCode;
        final weight = draft.weightCtrl.text.trim().isEmpty
            ? null
            : draft.weightCtrl.text.trim();

        created.add(ProductModel(
          id: 'prod_${stamp}_$i',
          name: name,
          designCode: code,
          categoryId: category.id,
          categoryName: category.name,
          imageUrls: [imageUrl],
          weight: weight,
          material: defaultMaterial,
          isAvailable: true,
          isFeatured: _showOnHome,
          isNewArrival: true,
          createdAt: now.add(Duration(milliseconds: i)),
        ));

        if (mounted) {
          setState(() => _savedCount = i + 1);
        }
      }

      if (created.isEmpty) {
        if (mounted) {
          setState(() => _saving = false);
          _say('Could not process the selected photos.');
        }
        return;
      }

      final ok = await store.saveProducts(created);
      if (!mounted) return;
      setState(() => _saving = false);

      if (!ok) {
        _say('Could not save products to local database.');
        return;
      }

      final addMore = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.check_circle, color: AppTheme.accentEmerald, size: 56),
          title: Text('${created.length} ${created.length == 1 ? 'product' : 'products'} added!'),
          content: const Text(
            'All products are saved on your phone and live in the catalog.',
            textAlign: TextAlign.center,
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Done')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add more')),
          ],
        ),
      );
      if (!mounted) return;
      if (addMore == true) {
        setState(() {
          for (final d in _drafts) {
            d.dispose();
          }
          _drafts.clear();
          _defaultMaterialCtrl.clear();
        });
      } else {
        Navigator.pop(context);
      }
    } catch (e) {
      debugPrint('Bulk save error: $e');
      if (mounted) {
        setState(() => _saving = false);
        _say('Could not save products. Please try again.');
      }
    }
  }

  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave without saving?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Stay')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Leave')),
        ],
      ),
    );
    if (leave == true && mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!context.watch<AuthService>().isAdmin) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Only the admin can do this.')),
      );
    }

    return PopScope(
      canPop: _drafts.isEmpty && !_saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) _confirmLeave();
      },
      child: Scaffold(
      backgroundColor: AppTheme.backgroundCream,
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceWhite,
        title: Text(
          'Bulk Add Products',
          style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.w600),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Pick many photos from your phone gallery at once — each photo becomes a product automatically.',
                style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textMedium, height: 1.4),
              ),
              _step('1', 'Choose Photos (${_drafts.length} selected)'),
              Row(children: [
                Expanded(
                  child: _photoButton(
                    Icons.photo_library_outlined,
                    'Choose photos',
                    ImageSource.gallery,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _photoButton(
                    Icons.photo_camera_outlined,
                    'Take photo',
                    ImageSource.camera,
                  ),
                ),
              ]),
              _step('2', 'Category (for all selected photos)'),
              _categorySection(),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: AppTheme.primaryGold,
                title: const Text('Show on Home screen'),
                value: _showOnHome,
                onChanged: _saving ? null : (v) => setState(() => _showOnHome = v),
              ),
              TextField(
                controller: _defaultMaterialCtrl,
                enabled: !_saving,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  hintText: 'Material for all (optional, e.g. 22K Gold)',
                  filled: true,
                  fillColor: AppTheme.surfaceWhite,
                ),
              ),
              if (_drafts.isNotEmpty) ...[
                _step('3', 'Review Names (optional to edit)'),
                for (var i = 0; i < _drafts.length; i++) _draftCard(i),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _drafts.isEmpty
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
                        if (_saving && _drafts.isNotEmpty) ...[
                          LinearProgressIndicator(
                            value: _savedCount / _drafts.length,
                            color: AppTheme.primaryGold,
                            backgroundColor: AppTheme.paleGold,
                          ),
                          const SizedBox(height: 6),
                        ],
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: ElevatedButton.icon(
                            onPressed: _saving ? null : _saveAll,
                            icon: Icon(_saving ? Icons.hourglass_top : Icons.check),
                            label: Text(
                              _saving
                                  ? 'SAVING $_savedCount / ${_drafts.length}...'
                                  : 'SAVE ALL (${_drafts.length} ${_drafts.length == 1 ? 'PRODUCT' : 'PRODUCTS'})',
                              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryGold,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
      ),
    );
  }

  Widget _draftCard(int index) {
    final item = _drafts[index];
    return Card(
      color: AppTheme.surfaceWhite,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.memory(
                  item.bytes,
                  width: 84,
                  height: 84,
                  fit: BoxFit.cover,
                ),
              ),
              Positioned(
                top: 0,
                right: 0,
                child: IconButton.filled(
                  tooltip: 'Remove',
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(backgroundColor: Colors.black54),
                  icon: const Icon(Icons.close, size: 14, color: Colors.white),
                  onPressed: _saving
                      ? null
                      : () => setState(() {
                            final removed = _drafts.removeAt(index);
                            removed.dispose();
                          }),
                ),
              ),
            ]),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                children: [
                  TextField(
                    controller: item.nameCtrl,
                    enabled: !_saving,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) => item.autoNamed = false,
                    decoration: const InputDecoration(
                      labelText: 'Product Name',
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: item.codeCtrl,
                        enabled: !_saving,
                        decoration: const InputDecoration(
                          hintText: 'Code (auto)',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: item.weightCtrl,
                        enabled: !_saving,
                        decoration: const InputDecoration(
                          hintText: 'Weight (e.g. 22g)',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                      ),
                    ),
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _step(String number, String title) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 10),
        child: Row(children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: AppTheme.primaryGold,
            child: Text(number, style: const TextStyle(color: Colors.white, fontSize: 13)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(title, style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
        ]),
      );

  Widget _photoButton(IconData icon, String label, ImageSource source) => OutlinedButton(
        onPressed: _saving ? null : () => _addPhotos(source),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppTheme.primaryGold,
          backgroundColor: AppTheme.surfaceWhite,
          side: const BorderSide(color: AppTheme.primaryGold, width: 1.5),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Column(children: [
          Icon(icon, size: 28),
          const SizedBox(height: 6),
          Text(label, style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
        ]),
      );

  Widget _categorySection() => ListenableBuilder(
        listenable: CatalogStore.instance,
        builder: (ctx, _) => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in CatalogStore.instance.categories)
              ChoiceChip(
                label: Text(c.name),
                selected: _categoryId == c.id,
                selectedColor: AppTheme.primaryGold,
                labelStyle: TextStyle(
                  color: _categoryId == c.id ? Colors.white : AppTheme.textDark,
                ),
                onSelected: _saving
                    ? null
                    : (_) => setState(() {
                          _categoryId = c.id;
                          _refreshAutoNames();
                        }),
              ),
            ActionChip(
              avatar: const Icon(Icons.add, size: 18),
              label: const Text('New'),
              onPressed: _saving ? null : _newCategory,
            ),
          ],
        ),
      );
}

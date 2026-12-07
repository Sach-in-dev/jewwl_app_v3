import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../models/product_model.dart';
import '../../services/auth_service.dart';
import '../../services/catalog_store.dart';
import '../../services/local_image_storage.dart';
import '../../widgets/app_image.dart';

/// Add or edit a product. Only a photo, a name and a category are needed.
/// Pass a [ProductModel] as the route argument to edit it.
class ProductFormScreen extends StatefulWidget {
  const ProductFormScreen({super.key});
  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  static const _maxPhotos = 5;

  final _name = TextEditingController();
  final _code = TextEditingController();
  final _weight = TextEditingController();
  final _material = TextEditingController();
  final _description = TextEditingController();
  final List<String> _photos = [];
  String? _categoryId;
  bool _showOnHome = true;
  bool _saving = false;
  bool _changed = false;
  bool _initialised = false;
  ProductModel? _editing;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialised) return;
    _initialised = true;
    final arg = ModalRoute.of(context)?.settings.arguments;
    if (arg is ProductModel) {
      _editing = arg;
      _name.text = arg.name;
      _code.text = arg.designCode;
      _weight.text = arg.weight ?? '';
      _material.text = arg.material ?? '';
      _description.text = arg.description;
      _photos.addAll(arg.imageUrls);
      _categoryId = arg.categoryId;
      _showOnHome = arg.isFeatured;
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _code, _weight, _material, _description]) {
      c.dispose();
    }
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

  Future<void> _addPhotos(ImageSource source) async {
    try {
      final picker = ImagePicker();
      // Photos are shrunk so they load fast and take little space.
      final List<XFile> files;
      if (source == ImageSource.camera) {
        final shot = await picker.pickImage(
            source: source, maxWidth: 900, maxHeight: 900, imageQuality: 70);
        files = shot == null ? [] : [shot];
      } else {
        files = await picker.pickMultiImage(maxWidth: 900, maxHeight: 900, imageQuality: 70);
      }
      for (final file in files) {
        if (_photos.length >= _maxPhotos) {
          if (mounted) _say('You can add up to $_maxPhotos photos.');
          break;
        }
        final bytes = await file.readAsBytes();
        final savedPath = await LocalImageStorage.savePhoto(bytes, prefix: 'prod');
        if (savedPath != null) {
          _photos.add(savedPath);
          _changed = true;
        }
      }
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('Photo pick failed: $e');
      if (mounted) _say('Could not open photos. Please allow photo access and try again.');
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
      _changed = true;
    });
  }

  Future<void> _save() async {
    if (_photos.isEmpty) return _say('Please add at least one photo.');
    if (_name.text.trim().isEmpty) return _say('Please type the product name.');
    if (_categoryId == null) return _say('Please choose a category.');

    setState(() => _saving = true);
    final old = _editing;
    final category = CatalogStore.instance.categories.firstWhere((c) => c.id == _categoryId);
    final sameCategory = old?.categoryId == category.id;
    final now = DateTime.now();
    String? optional(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

    final ok = await CatalogStore.instance.saveProduct(ProductModel(
      id: old?.id ?? 'prod_${now.millisecondsSinceEpoch}',
      name: _name.text.trim(),
      // A code is made automatically if none is typed.
      designCode: optional(_code) ?? 'VRS-${now.millisecondsSinceEpoch % 1000000}',
      description: _description.text.trim(),
      categoryId: category.id,
      categoryName: category.name,
      subcategoryId: sameCategory ? old?.subcategoryId : null,
      subcategoryName: sameCategory ? old?.subcategoryName : null,
      imageUrls: List.of(_photos),
      variations: old?.variations ?? const [],
      weight: optional(_weight),
      material: optional(_material),
      purity: old?.purity,
      isAvailable: old?.isAvailable ?? true,
      isFeatured: _showOnHome,
      isNewArrival: old?.isNewArrival ?? true,
      sortOrder: old?.sortOrder ?? 0,
      createdAt: old?.createdAt ?? now,
    ));

    if (!mounted) return;
    setState(() => _saving = false);
    if (!ok) {
      _say('Could not save. Storage is full - remove some photos or old products.');
      return;
    }
    _changed = false;
    if (old != null) {
      _say('Changes saved', error: false);
      Navigator.pop(context);
      return;
    }
    await _afterAdd();
  }

  Future<void> _afterAdd() async {
    final another = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.check_circle, color: AppTheme.accentEmerald, size: 56),
        title: const Text('Product added!'),
        content: const Text('Your customers can see it now on this device.', textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Done')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add another')),
        ],
      ),
    );
    if (!mounted) return;
    if (another == true) {
      setState(() {
        _photos.clear();
        for (final c in [_name, _code, _weight, _material, _description]) {
          c.clear();
        }
      });
    } else {
      Navigator.pop(context);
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
      setState(() => _changed = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!context.watch<AuthService>().isAdmin) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('Only the admin can do this.')));
    }
    return PopScope(
      canPop: !_changed,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        backgroundColor: AppTheme.backgroundCream,
        appBar: AppBar(
          backgroundColor: AppTheme.surfaceWhite,
          title: Text(_editing == null ? 'Add Product' : 'Edit Product',
              style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.w600)),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(padding: const EdgeInsets.all(16), children: [
              _step('1', 'Photos'),
              _photoSection(),
              _step('2', 'Name'),
              _field(_name, 'For example: Gold Jhumka'),
              _step('3', 'Category'),
              _categorySection(),
              const SizedBox(height: 16),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: AppTheme.primaryGold,
                title: const Text('Show on Home screen'),
                value: _showOnHome,
                onChanged: (v) => setState(() {
                  _showOnHome = v;
                  _changed = true;
                }),
              ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('More details (not required)'),
                maintainState: true,
                children: [
                  const SizedBox(height: 4),
                  _field(_code, 'Design code (made automatically if empty)'),
                  const SizedBox(height: 10),
                  _field(_weight, 'Weight, for example 22g'),
                  const SizedBox(height: 10),
                  _field(_material, 'Material, for example 22K Gold'),
                  const SizedBox(height: 10),
                  _field(_description, 'Description', lines: 3),
                  const SizedBox(height: 8),
                ],
              ),
              const SizedBox(height: 16),
            ]),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 528),
                child: SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.check),
                    label: Text(_saving ? 'Saving...' : 'SAVE PRODUCT',
                        style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700)),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryGold, foregroundColor: Colors.white),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _step(String number, String title) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 10),
        child: Row(children: [
          CircleAvatar(
              radius: 13,
              backgroundColor: AppTheme.primaryGold,
              child: Text(number, style: const TextStyle(color: Colors.white, fontSize: 13))),
          const SizedBox(width: 10),
          Text(title, style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w600)),
        ]),
      );

  Widget _field(TextEditingController controller, String hint, {int lines = 1}) => TextField(
        controller: controller,
        maxLines: lines,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) {
          if (!_changed) setState(() => _changed = true);
        },
        decoration: InputDecoration(hintText: hint, filled: true, fillColor: AppTheme.surfaceWhite),
      );

  Widget _photoSection() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: _photoButton(Icons.photo_library_outlined, 'Choose photos', ImageSource.gallery)),
          const SizedBox(width: 12),
          Expanded(child: _photoButton(Icons.photo_camera_outlined, 'Take photo', ImageSource.camera)),
        ]),
        if (_photos.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (var i = 0; i < _photos.length; i++)
              Stack(children: [
                ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: AppImage(_photos[i], width: 96, height: 96)),
                Positioned(
                  top: 0,
                  right: 0,
                  child: IconButton.filled(
                    tooltip: 'Remove photo',
                    visualDensity: VisualDensity.compact,
                    style: IconButton.styleFrom(backgroundColor: Colors.black54),
                    icon: const Icon(Icons.close, size: 16, color: Colors.white),
                    onPressed: () => setState(() {
                      _photos.removeAt(i);
                      _changed = true;
                    }),
                  ),
                ),
              ]),
          ]),
        ],
      ]);

  Widget _photoButton(IconData icon, String label, ImageSource source) => OutlinedButton(
        onPressed: () => _addPhotos(source),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppTheme.primaryGold,
          backgroundColor: AppTheme.surfaceWhite,
          side: const BorderSide(color: AppTheme.primaryGold, width: 1.5),
          padding: const EdgeInsets.symmetric(vertical: 18),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Column(children: [
          Icon(icon, size: 30),
          const SizedBox(height: 6),
          Text(label, style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
        ]),
      );

  Widget _categorySection() => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final c in CatalogStore.instance.categories)
          ChoiceChip(
            label: Text(c.name),
            selected: _categoryId == c.id,
            selectedColor: AppTheme.primaryGold,
            labelStyle: TextStyle(color: _categoryId == c.id ? Colors.white : AppTheme.textDark),
            onSelected: (_) => setState(() {
              _categoryId = c.id;
              _changed = true;
            }),
          ),
        ActionChip(avatar: const Icon(Icons.add, size: 18), label: const Text('New'), onPressed: _newCategory),
      ]);
}

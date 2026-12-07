import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../models/product_model.dart';
import '../../services/auth_service.dart';
import '../../services/catalog_store.dart';
import '../../widgets/app_image.dart';

/// The admin's list of products: add, edit, hide or delete.
class ManageProductsScreen extends StatefulWidget {
  const ManageProductsScreen({super.key});
  @override
  State<ManageProductsScreen> createState() => _ManageProductsScreenState();
}

class _ManageProductsScreenState extends State<ManageProductsScreen> {
  String _query = '';

  Future<void> _setShown(ProductModel p, bool shown) async {
    final ok = await CatalogStore.instance.saveProduct(ProductModel(
      id: p.id,
      name: p.name,
      designCode: p.designCode,
      description: p.description,
      categoryId: p.categoryId,
      categoryName: p.categoryName,
      subcategoryId: p.subcategoryId,
      subcategoryName: p.subcategoryName,
      imageUrls: p.imageUrls,
      variations: p.variations,
      weight: p.weight,
      material: p.material,
      purity: p.purity,
      isAvailable: shown,
      isFeatured: p.isFeatured,
      isNewArrival: p.isNewArrival,
      sortOrder: p.sortOrder,
      createdAt: p.createdAt,
    ));
    if (!ok && mounted) _say('Could not save the change.');
  }

  Future<void> _delete(ProductModel p) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this product?'),
        content: Text('"${p.name}" will be removed for good.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep it')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete', style: TextStyle(color: AppTheme.errorRed))),
        ],
      ),
    );
    if (yes != true) return;
    final ok = await CatalogStore.instance.deleteProduct(p.id);
    if (mounted) _say(ok ? 'Product deleted' : 'Could not delete the product.');
  }

  void _say(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
  }

  @override
  Widget build(BuildContext context) {
    if (!context.watch<AuthService>().isAdmin) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('Only the admin can do this.')));
    }
    return Scaffold(
      backgroundColor: AppTheme.backgroundCream,
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceWhite,
        title: Text('My Products', style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.w600)),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.pushNamed(context, '/bulk-add-products'),
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Bulk Photos'),
          ),
          TextButton.icon(
            onPressed: () => Navigator.pushNamed(context, '/import-products'),
            icon: const Icon(Icons.upload_file),
            label: const Text('Import CSV'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add-product-from-list',
        backgroundColor: AppTheme.primaryGold,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_a_photo),
        label: const Text('Add Product'),
        onPressed: () => Navigator.pushNamed(context, '/add-product'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListenableBuilder(
            listenable: CatalogStore.instance,
            builder: (context, _) {
              final q = _query.trim().toLowerCase();
              final list = CatalogStore.instance.allProducts
                  .where((p) =>
                      p.name.toLowerCase().contains(q) || p.designCode.toLowerCase().contains(q))
                  .toList();
              return Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Find a product',
                        filled: true,
                        fillColor: AppTheme.surfaceWhite),
                  ),
                ),
                Expanded(
                  child: list.isEmpty
                      ? const Center(child: Text('No products found'))
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                          itemCount: list.length,
                          itemBuilder: (ctx, i) => _row(list[i]),
                        ),
                ),
              ]);
            },
          ),
        ),
      ),
    );
  }

  Widget _row(ProductModel p) => Card(
        key: ValueKey(p.id),
        color: AppTheme.surfaceWhite,
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(children: [
            Row(children: [
              ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: AppImage(p.primaryImage, width: 64, height: 64)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.name, style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text('${p.categoryName} • ${p.designCode}',
                      style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textLight)),
                ]),
              ),
            ]),
            const SizedBox(height: 4),
            Row(children: [
              Switch(
                  value: p.isAvailable,
                  activeThumbColor: AppTheme.accentEmerald,
                  onChanged: (v) => _setShown(p, v)),
              const SizedBox(width: 4),
              Expanded(
                  child: Text(p.isAvailable ? 'Shown' : 'Hidden',
                      style: GoogleFonts.inter(fontSize: 13))),
              TextButton.icon(
                  onPressed: () => Navigator.pushNamed(context, '/add-product', arguments: p),
                  icon: const Icon(Icons.edit, size: 18),
                  label: const Text('Edit')),
              TextButton.icon(
                  onPressed: () => _delete(p),
                  style: TextButton.styleFrom(foregroundColor: AppTheme.errorRed),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Delete')),
            ]),
          ]),
        ),
      );
}

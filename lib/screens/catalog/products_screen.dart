import '../../widgets/product_grid_delegate.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../models/category_model.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/cart_provider.dart';
import '../../widgets/product_card.dart';
import '../../widgets/loading_shimmer.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});
  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  String _sortBy = 'latest';
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final category = ModalRoute.of(context)?.settings.arguments as CategoryModel?;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<CatalogProvider>().selectCategory(category?.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final category = ModalRoute.of(context)?.settings.arguments as CategoryModel?;

    return Scaffold(
      backgroundColor: AppTheme.backgroundCream,
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceWhite,
        title: Text(category?.name ?? 'Products',
          style: GoogleFonts.playfairDisplay(fontSize: 20, fontWeight: FontWeight.w600)),
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios, size: 20), onPressed: () => Navigator.pop(context)),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort, color: AppTheme.textDark),
            onSelected: (val) {
              setState(() => _sortBy = val);
              context.read<CatalogProvider>().setSortBy(val);
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(value: 'latest', child: Row(children: [
                if (_sortBy == 'latest') const Icon(Icons.check, size: 16, color: AppTheme.primaryGold),
                if (_sortBy == 'latest') const SizedBox(width: 8),
                const Text('Latest'),
              ])),
              PopupMenuItem(value: 'name_asc', child: Row(children: [
                if (_sortBy == 'name_asc') const Icon(Icons.check, size: 16, color: AppTheme.primaryGold),
                if (_sortBy == 'name_asc') const SizedBox(width: 8),
                const Text('Name A-Z'),
              ])),
              PopupMenuItem(value: 'name_desc', child: Row(children: [
                if (_sortBy == 'name_desc') const Icon(Icons.check, size: 16, color: AppTheme.primaryGold),
                if (_sortBy == 'name_desc') const SizedBox(width: 8),
                const Text('Name Z-A'),
              ])),
            ],
          ),
        ],
      ),
      body: Consumer<CatalogProvider>(
        builder: (context, catalog, _) {
          // Subcategory chips
          final subcategories = category != null ? catalog.getSubcategories(category.id) : <SubcategoryModel>[];
          final products = catalog.products;

          return Column(
            children: [
              if (subcategories.isNotEmpty)
                Container(
                  height: 50, color: AppTheme.surfaceWhite,
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    scrollDirection: Axis.horizontal,
                    itemCount: subcategories.length + 1,
                    itemBuilder: (ctx, i) {
                      if (i == 0) {
                        return Padding(padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(label: Text('All', style: GoogleFonts.inter(fontSize: 12)),
                            selected: catalog.selectedSubcategoryId == null,
                            selectedColor: AppTheme.primaryGold,
                            labelStyle: TextStyle(color: catalog.selectedSubcategoryId == null ? Colors.white : AppTheme.textDark),
                            onSelected: (_) => catalog.selectSubcategory(null)));
                      }
                      final sub = subcategories[i - 1];
                      return Padding(padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(label: Text(sub.name, style: GoogleFonts.inter(fontSize: 12)),
                          selected: catalog.selectedSubcategoryId == sub.id,
                          selectedColor: AppTheme.primaryGold,
                          labelStyle: TextStyle(color: catalog.selectedSubcategoryId == sub.id ? Colors.white : AppTheme.textDark),
                          onSelected: (_) => catalog.selectSubcategory(sub.id)));
                    },
                  ),
                ),
              // Products count
              Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('${products.length} designs', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textLight)),
                ])),
              // Products Grid
              Expanded(
                child: catalog.isLoading
                    ? const LoadingShimmer(itemCount: 6)
                    : products.isEmpty
                        ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(Icons.search_off, size: 48, color: AppTheme.primaryGold.withValues(alpha: 0.4)),
                            const SizedBox(height: 12),
                            Text('No products found', style: GoogleFonts.inter(fontSize: 16, color: AppTheme.textLight)),
                          ]))
                        : GridView.builder(
                            padding: const EdgeInsets.all(12),
                            gridDelegate: const ProductGridDelegate(),
                            itemCount: products.length,
                            itemBuilder: (ctx, i) {
                              final p = products[i];
                              return ProductCard(product: p,
                                onTap: () => Navigator.pushNamed(context, '/product-detail', arguments: p),
                                onAddToCart: () {
                                  context.read<CartProvider>().addToCart(p);
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                    content: Text('${p.name} added to cart'),
                                    backgroundColor: AppTheme.accentEmerald,
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    duration: const Duration(seconds: 1)));
                                });
                            }),
              ),
            ],
          );
        },
      ),
    );
  }
}

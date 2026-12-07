import '../../widgets/product_grid_delegate.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/cart_provider.dart';
import '../../widgets/product_card.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusNode.requestFocus());
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundCream,
      appBar: AppBar(backgroundColor: AppTheme.surfaceWhite, elevation: 0,
        titleSpacing: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios, size: 20), onPressed: () => Navigator.pop(context)),
        title: TextField(
          controller: _controller, focusNode: _focusNode,
          style: GoogleFonts.inter(fontSize: 15, color: AppTheme.textDark),
          decoration: InputDecoration(
            hintText: 'Search designs, codes, categories...',
            hintStyle: GoogleFonts.inter(fontSize: 14, color: AppTheme.textLight),
            border: InputBorder.none, contentPadding: const EdgeInsets.symmetric(vertical: 12)),
          onChanged: (val) {
            setState(() {});
            context.read<CatalogProvider>().searchProducts(val);
          },
        ),
        actions: [
          if (_controller.text.isNotEmpty)
            IconButton(icon: const Icon(Icons.clear, size: 20), onPressed: () {
              setState(() => _controller.clear());
              context.read<CatalogProvider>().searchProducts('');
            }),
        ],
      ),
      body: Consumer<CatalogProvider>(builder: (context, catalog, _) {
        if (catalog.searchQuery.isEmpty) {
          return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.search, size: 64, color: AppTheme.primaryGold.withValues(alpha: 0.3)),
            const SizedBox(height: 16),
            Text('Search our catalog', style: GoogleFonts.playfairDisplay(fontSize: 20, color: AppTheme.textLight)),
            const SizedBox(height: 8),
            Text('Find designs by name, code, or category', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textLight)),
          ]));
        }
        if (catalog.searchResults.isEmpty) {
          return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.search_off, size: 48, color: AppTheme.primaryGold.withValues(alpha: 0.4)),
            const SizedBox(height: 12),
            Text('No results found', style: GoogleFonts.inter(fontSize: 16, color: AppTheme.textLight)),
            Text('Try a different search term', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textLight)),
          ]));
        }
        return Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Text('${catalog.searchResults.length} results found',
              style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textLight))),
          Expanded(child: GridView.builder(padding: const EdgeInsets.all(12),
            gridDelegate: const ProductGridDelegate(),
            itemCount: catalog.searchResults.length,
            itemBuilder: (ctx, i) {
              final p = catalog.searchResults[i];
              return ProductCard(product: p,
                onTap: () => Navigator.pushNamed(context, '/product-detail', arguments: p),
                onAddToCart: () {
                  context.read<CartProvider>().addToCart(p);
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(content: Text('${p.name} added to cart'),
                      backgroundColor: AppTheme.accentEmerald, behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      duration: const Duration(seconds: 1)));
                });
            })),
        ]);
      }),
    );
  }
}

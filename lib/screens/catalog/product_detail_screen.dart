import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../widgets/app_image.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import '../../config/theme.dart';
import '../../models/product_model.dart';
import '../../providers/cart_provider.dart';

class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({super.key});
  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  int _currentImageIndex = 0;
  String? _selectedVariation;

  @override
  Widget build(BuildContext context) {
    final product = ModalRoute.of(context)?.settings.arguments as ProductModel?;
    if (product == null) return const Scaffold(body: Center(child: Text('Product not found')));

    return Scaffold(
      backgroundColor: AppTheme.backgroundCream,
      body: CustomScrollView(
        slivers: [
          // Image Gallery AppBar
          SliverAppBar(
            expandedHeight: MediaQuery.of(context).size.height * 0.45,
            pinned: true,
            backgroundColor: AppTheme.surfaceWhite,
            leading: Padding(padding: const EdgeInsets.all(8),
              child: CircleAvatar(backgroundColor: Colors.black.withValues(alpha: 0.3),
                child: IconButton(icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 18),
                  onPressed: () => Navigator.pop(context)))),
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(children: [
                // Image PageView
                PageView.builder(
                  itemCount: product.imageUrls.isEmpty ? 1 : product.imageUrls.length,
                  onPageChanged: (i) => setState(() => _currentImageIndex = i),
                  itemBuilder: (ctx, i) {
                    if (product.imageUrls.isEmpty) {
                      return Container(color: AppTheme.paleGold,
                        child: const Icon(Icons.diamond_outlined, size: 80, color: AppTheme.primaryGold));
                    }
                    return GestureDetector(
                      onTap: () => _openGallery(product, i),
                      child: AppImage(product.imageUrls[i]));
                  },
                ),
                // Image Indicators
                if (product.imageUrls.length > 1)
                  Positioned(bottom: 16, left: 0, right: 0,
                    child: Row(mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(product.imageUrls.length, (i) => AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: _currentImageIndex == i ? 24 : 8, height: 8,
                        decoration: BoxDecoration(
                          color: _currentImageIndex == i ? AppTheme.primaryGold : Colors.white.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(4)))))),
                // Badges
                if (product.isNewArrival || product.isFeatured)
                  Positioned(top: 100, left: 16, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (product.isNewArrival) _badge('NEW ARRIVAL', AppTheme.accentEmerald),
                    if (product.isFeatured) ...[const SizedBox(height: 6), _badge('FEATURED', AppTheme.primaryGold)],
                  ])),
              ]),
            ),
          ),
          // Product Details
          SliverToBoxAdapter(
            child: Container(
              decoration: const BoxDecoration(color: AppTheme.surfaceWhite,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
              child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // Category breadcrumb
                Row(children: [
                  Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: AppTheme.paleGold.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(4)),
                    child: Text(product.categoryName, style: GoogleFonts.inter(fontSize: 11, color: AppTheme.darkGold, fontWeight: FontWeight.w500))),
                  if (product.subcategoryName != null) ...[
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Icon(Icons.chevron_right, size: 14, color: AppTheme.textLight)),
                    Text(product.subcategoryName!, style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textLight)),
                  ],
                ]),
                const SizedBox(height: 12),
                // Product Name
                Text(product.name, style: GoogleFonts.playfairDisplay(fontSize: 24, fontWeight: FontWeight.w600, color: AppTheme.textDark)),
                const SizedBox(height: 6),
                // Design Code
                Row(children: [
                  Icon(Icons.qr_code, size: 16, color: AppTheme.primaryGold.withValues(alpha: 0.7)),
                  const SizedBox(width: 6),
                  Text('Design Code: ${product.designCode}', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500, color: AppTheme.primaryGold, letterSpacing: 0.5)),
                ]),
                const SizedBox(height: 16),
                Divider(color: AppTheme.primaryGold.withValues(alpha: 0.12)),
                const SizedBox(height: 16),
                // Description
                Text('Description', style: GoogleFonts.playfairDisplay(fontSize: 17, fontWeight: FontWeight.w600, color: AppTheme.textDark)),
                const SizedBox(height: 8),
                Text(product.description, style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textMedium, height: 1.6)),
                const SizedBox(height: 20),
                // Specifications
                if (product.weight != null || product.material != null || product.purity != null) ...[
                  Text('Specifications', style: GoogleFonts.playfairDisplay(fontSize: 17, fontWeight: FontWeight.w600, color: AppTheme.textDark)),
                  const SizedBox(height: 12),
                  _specRow('Weight', product.weight),
                  _specRow('Material', product.material),
                  _specRow('Purity', product.purity),
                  const SizedBox(height: 20),
                ],
                // Variations
                if (product.variations.isNotEmpty) ...[
                  Text('Available Variations', style: GoogleFonts.playfairDisplay(fontSize: 17, fontWeight: FontWeight.w600, color: AppTheme.textDark)),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8,
                    children: product.variations.map((v) => ChoiceChip(
                      label: Text(v.name, style: GoogleFonts.inter(fontSize: 13)),
                      selected: _selectedVariation == v.name,
                      selectedColor: AppTheme.primaryGold,
                      labelStyle: TextStyle(color: _selectedVariation == v.name ? Colors.white : AppTheme.textDark),
                      onSelected: (_) => setState(() => _selectedVariation = _selectedVariation == v.name ? null : v.name),
                    )).toList()),
                  if (_selectedVariation != null) ...[
                    const SizedBox(height: 12),
                    Builder(builder: (ctx) {
                      final v = product.variations.firstWhere((x) => x.name == _selectedVariation);
                      return Container(padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: AppTheme.paleGold.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(8)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          if (v.sku != null) _specRow('SKU', v.sku),
                          if (v.weight != null) _specRow('Weight', v.weight),
                          if (v.material != null) _specRow('Material', v.material),
                          if (v.size != null) _specRow('Size', v.size),
                        ]));
                    }),
                  ],
                  const SizedBox(height: 20),
                ],
                // Image count
                Row(children: [
                  Icon(Icons.photo_library_outlined, size: 16, color: AppTheme.textLight),
                  const SizedBox(width: 6),
                  Text('${product.imageUrls.length} high-quality images', style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textLight)),
                ]),
                const SizedBox(height: 100), // Space for bottom bar
              ])),
            ),
          ),
        ],
      ),
      // Bottom Action Bar
      bottomNavigationBar: Container(padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: AppTheme.surfaceWhite,
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, -4))]),
        child: SafeArea(child: Row(children: [
          Expanded(flex: 4, child: OutlinedButton.icon(
            onPressed: () {
              final cart = context.read<CartProvider>();
              if (!cart.isInCart(product.id, variationName: _selectedVariation)) {
                cart.addToCart(product, variationName: _selectedVariation);
              }
              Navigator.pushNamed(context, '/enquiry');
            }, icon: const Icon(Icons.mail_outline, size: 18),
            label: Text('Bulk Enquiry', style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 13)),
            style: OutlinedButton.styleFrom(foregroundColor: AppTheme.primaryGold,
              side: const BorderSide(color: AppTheme.primaryGold, width: 1.5),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium))))),
          const SizedBox(width: 12),
          Expanded(flex: 5, child: ElevatedButton.icon(
            onPressed: () {
              context.read<CartProvider>().addToCart(product, variationName: _selectedVariation);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text('${product.name} added to enquiry cart'),
                backgroundColor: AppTheme.accentEmerald, behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                action: SnackBarAction(label: 'VIEW CART', textColor: Colors.white,
                  onPressed: () => Navigator.pushNamedAndRemoveUntil(context, '/home', (r) => false, arguments: {'tab': 2}))));
            },
            icon: const Icon(Icons.add_shopping_cart, size: 18),
            label: Text('Add to Cart', style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14)),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryGold, foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium))))),
        ]))),
    );
  }

  void _openGallery(ProductModel product, int index) {
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white,
          title: Text(product.name, style: GoogleFonts.inter(fontSize: 14))),
        body: PhotoViewGallery.builder(
          itemCount: product.imageUrls.length,
          pageController: PageController(initialPage: index),
          backgroundDecoration: const BoxDecoration(color: Colors.black),
          builder: (ctx, i) => PhotoViewGalleryPageOptions(
            imageProvider: appImageProvider(product.imageUrls[i]),
            minScale: PhotoViewComputedScale.contained,
            maxScale: PhotoViewComputedScale.covered * 3),
        ),
      ),
    ));
  }

  Widget _badge(String text, Color color) {
    return Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
      child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1)));
  }

  Widget _specRow(String label, String? value) {
    if (value == null) return const SizedBox();
    return Padding(padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        SizedBox(width: 80, child: Text(label, style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textLight))),
        Expanded(child: Text(value, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500, color: AppTheme.textDark))),
      ]));
  }
}

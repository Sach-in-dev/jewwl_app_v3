import '../../config/constants.dart';
import '../../widgets/product_grid_delegate.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../widgets/app_image.dart';
import '../../widgets/brand_logo.dart';
import '../../config/theme.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/cart_provider.dart';
import '../../services/auth_service.dart';
import '../../services/session_service_local.dart';
import '../../services/cart_activity_service.dart';
import '../../services/enquiry_service.dart';
import '../../services/sync_client.dart';
import '../../widgets/product_card.dart';
import '../../widgets/category_card.dart';
import '../../widgets/loading_shimmer.dart';
import '../../widgets/server_sync_dialog.dart';

class HomeScreen extends StatefulWidget {
  final int initialTab;
  const HomeScreen({super.key, this.initialTab = 0});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late int _currentNavIndex;
  Timer? _sessionTimer;

  @override
  void initState() {
    super.initState();
    _currentNavIndex = widget.initialTab;

    // Wire cart services for activity logging
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final cart = context.read<CartProvider>();
      final activityService = context.read<CartActivityService>();
      final authService = context.read<AuthService>();
      cart.setServices(activityService, authService);

      // Start session check timer (every 60 seconds)
      _startSessionTimer();
    });
  }

  void _startSessionTimer() {
    _sessionTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      _checkSession();
    });
  }

  Future<void> _checkSession() async {
    final auth = context.read<AuthService>();
    if (auth.isAdmin) return; // Admin sessions don't expire

    final session = context.read<SessionService>();
    final phone = auth.currentUser?.phone ?? '';
    if (phone.isEmpty) return;

    if (SyncClient.instance.isConfigured) {
      await session.syncFromServer();
      if (!mounted) return;
    }

    if (!session.isSessionValid(phone)) {
      _sessionTimer?.cancel();
      _showSessionExpiredDialog();
    }
  }

  Future<void> _syncNow({bool showFeedback = true}) async {
    if (!SyncClient.instance.isConfigured) {
      await showServerSyncDialog(context);
      return;
    }
    final ok = await syncAllServices(context);
    if (!mounted || !showFeedback) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(
          ok ? 'Catalog synced with PC server' : 'Using offline catalog (PC server unreachable)',
          style: GoogleFonts.inter(),
        ),
        backgroundColor: ok ? AppTheme.accentEmerald : AppTheme.textMedium,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ));
  }

  void _showSessionExpiredDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(children: [
          Icon(Icons.timer_off, color: AppTheme.errorRed, size: 28),
          const SizedBox(width: 10),
          Text('Session Expired', style: GoogleFonts.playfairDisplay(fontSize: 20, fontWeight: FontWeight.w600)),
        ]),
        content: Text(
          'Your login session has expired. Please contact the admin to extend your access.',
          style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textMedium, height: 1.5)),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.read<AuthService>().signOut();
              Navigator.of(context).pushNamedAndRemoveUntil('/login', (r) => false);
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryGold, foregroundColor: Colors.white),
            child: Text('OK', style: GoogleFonts.inter(fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundCream,
      body: IndexedStack(
        index: _currentNavIndex,
        children: [
          _buildHomeTab(),
          _buildCategoriesTab(),
          _buildCartTab(),
          _buildProfileTab(),
        ],
      ),
      // Admin: one big button to add a product from Home or Catalog.
      floatingActionButton: context.watch<AuthService>().isAdmin && _currentNavIndex < 2
          ? FloatingActionButton.extended(
              heroTag: 'add-product-from-home',
              backgroundColor: AppTheme.primaryGold,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_a_photo),
              label: const Text('Add Product'),
              onPressed: () => Navigator.pushNamed(context, '/add-product'))
          : null,
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  Widget _buildHomeTab() {
    return Consumer<CatalogProvider>(
      builder: (context, catalog, _) {
        return RefreshIndicator(
          color: AppTheme.primaryGold,
          onRefresh: () => _syncNow(showFeedback: false),
          child: CustomScrollView(
            slivers: [
              _buildAppBar(),
              _buildHeroBanner(),
              SliverToBoxAdapter(child: _sectionHeader('Collections', 'View All', () => setState(() => _currentNavIndex = 1))),
              SliverToBoxAdapter(child: _buildCategoryList(catalog)),
              SliverToBoxAdapter(child: _sectionHeader('Featured Designs', 'See All', () {})),
              _buildFeaturedGrid(catalog),
              SliverToBoxAdapter(child: _sectionHeader('New Arrivals', 'Browse', () {})),
              SliverToBoxAdapter(child: _buildNewArrivals(catalog)),
              const SliverToBoxAdapter(child: SizedBox(height: 20)),
            ],
          ),
        );
      },
    );
  }

  SliverAppBar _buildAppBar() {
    return SliverAppBar(
      floating: true, backgroundColor: AppTheme.surfaceWhite, elevation: 0,
      toolbarHeight: 70, automaticallyImplyLeading: false,
      title: const VarsoLogo(height: 40),
      actions: [
        IconButton(
          tooltip: 'Sync with PC server',
          icon: Icon(
            Icons.sync,
            color: context.watch<SyncClient>().isConnected ? AppTheme.accentEmerald : AppTheme.textDark,
          ),
          onPressed: _syncNow,
        ),
        IconButton(icon: const Icon(Icons.search, color: AppTheme.textDark), onPressed: () => Navigator.pushNamed(context, '/search')),
        Stack(children: [
          IconButton(icon: const Icon(Icons.shopping_bag_outlined, color: AppTheme.textDark), onPressed: () => setState(() => _currentNavIndex = 2)),
          Consumer<CartProvider>(builder: (context, cart, _) {
            if (cart.itemCount == 0) return const SizedBox();
            return Positioned(right: 6, top: 6, child: Container(padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(color: AppTheme.accentBurgundy, shape: BoxShape.circle),
              child: Text('${cart.itemCount}', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600))));
          }),
        ]),
        const SizedBox(width: 8),
      ],
    );
  }

  SliverToBoxAdapter _buildHeroBanner() {
    return SliverToBoxAdapter(
      child: Container(
        margin: const EdgeInsets.all(16), height: 200,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTheme.radiusXLarge),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [Color(0xFF1A1A2E), Color(0xFF0F3460)]),
          boxShadow: AppTheme.elevatedShadow,
        ),
        child: Stack(children: [
          Positioned(right: -30, top: -30, child: Container(width: 180, height: 180, decoration: BoxDecoration(shape: BoxShape.circle, color: AppTheme.primaryGold.withValues(alpha: 0.08)))),
          Positioned(right: 20, bottom: 20, child: Icon(Icons.diamond_outlined, size: 80, color: AppTheme.primaryGold.withValues(alpha: 0.15))),
          Padding(padding: const EdgeInsets.all(28), child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: AppTheme.primaryGold.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(20)),
              child: Text('NEW COLLECTION', style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: AppTheme.lightGold, letterSpacing: 2))),
            const SizedBox(height: 12),
            Text('Exclusive\nHeritage Designs', style: GoogleFonts.playfairDisplay(fontSize: 26, fontWeight: FontWeight.w700, color: Colors.white, height: 1.2)),
            const SizedBox(height: 12),
            Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(gradient: AppTheme.goldGradient, borderRadius: BorderRadius.circular(20)),
              child: Text('Explore Now →', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white))),
          ])),
        ]),
      ),
    );
  }

  Widget _buildCategoryList(CatalogProvider catalog) {
    if (catalog.isLoading) return const CategoryShimmer();
    return SizedBox(height: 160, child: ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16), scrollDirection: Axis.horizontal,
      itemCount: catalog.categories.length,
      itemBuilder: (ctx, i) {
        final cat = catalog.categories[i];
        return Padding(padding: const EdgeInsets.only(right: 12), child: SizedBox(width: 130,
          child: CategoryCard(category: cat, onTap: () => Navigator.pushNamed(context, '/products', arguments: cat))));
      },
    ));
  }

  Widget _buildFeaturedGrid(CatalogProvider catalog) {
    if (catalog.isLoading) return const SliverToBoxAdapter(child: LoadingShimmer(itemCount: 4));
    return SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverGrid(
        delegate: SliverChildBuilderDelegate((ctx, i) {
          final p = catalog.featuredProducts[i];
          return ProductCard(product: p,
            onTap: () => Navigator.pushNamed(context, '/product-detail', arguments: p),
            onAddToCart: () { context.read<CartProvider>().addToCart(p);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${p.name} added to cart'),
                backgroundColor: AppTheme.accentEmerald, behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)), duration: const Duration(seconds: 1)));
            });
        }, childCount: catalog.featuredProducts.length),
        gridDelegate: const ProductGridDelegate(),
      ),
    );
  }

  Widget _buildNewArrivals(CatalogProvider catalog) {
    if (catalog.isLoading) return const CategoryShimmer();
    return SizedBox(height: 260, child: ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16), scrollDirection: Axis.horizontal,
      itemCount: catalog.newArrivals.length,
      itemBuilder: (ctx, i) {
        final p = catalog.newArrivals[i];
        return Padding(padding: const EdgeInsets.only(right: 12), child: SizedBox(width: 170,
          child: ProductCard(product: p,
            onTap: () => Navigator.pushNamed(context, '/product-detail', arguments: p),
            onAddToCart: () => context.read<CartProvider>().addToCart(p))));
      },
    ));
  }

  Widget _sectionHeader(String title, String action, VoidCallback onAction) {
    return Padding(padding: const EdgeInsets.fromLTRB(16, 24, 16, 12), child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: GoogleFonts.playfairDisplay(fontSize: 22, fontWeight: FontWeight.w600, color: AppTheme.textDark)),
          const SizedBox(height: 2),
          Container(width: 40, height: 2.5, decoration: BoxDecoration(color: AppTheme.primaryGold, borderRadius: BorderRadius.circular(2))),
        ]),
        GestureDetector(onTap: onAction, child: Row(children: [
          Text(action, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500, color: AppTheme.primaryGold)),
          const SizedBox(width: 4),
          const Icon(Icons.arrow_forward_ios, size: 12, color: AppTheme.primaryGold),
        ])),
      ],
    ));
  }

  Widget _buildCategoriesTab() {
    return Consumer<CatalogProvider>(builder: (context, catalog, _) {
      return Scaffold(backgroundColor: AppTheme.backgroundCream,
        appBar: AppBar(title: Text('Collections', style: GoogleFonts.playfairDisplay(fontSize: 22, fontWeight: FontWeight.w600)),
          backgroundColor: AppTheme.surfaceWhite, automaticallyImplyLeading: false),
        body: catalog.isLoading ? const LoadingShimmer(itemCount: 8)
            : GridView.builder(padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 260, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.85),
                itemCount: catalog.categories.length,
                itemBuilder: (ctx, i) {
                  final cat = catalog.categories[i];
                  return CategoryCard(category: cat, isLarge: true,
                    onTap: () => Navigator.pushNamed(context, '/products', arguments: cat));
                }));
    });
  }

  Widget _buildCartTab() {
    return Consumer<CartProvider>(builder: (context, cart, _) {
      return Scaffold(backgroundColor: AppTheme.backgroundCream,
        appBar: AppBar(title: Text('Enquiry Cart', style: GoogleFonts.playfairDisplay(fontSize: 22, fontWeight: FontWeight.w600)),
          backgroundColor: AppTheme.surfaceWhite, automaticallyImplyLeading: false,
          actions: [if (cart.itemCount > 0) TextButton(onPressed: () => _confirmClearCart(cart),
            child: Text('Clear All', style: GoogleFonts.inter(color: AppTheme.errorRed, fontSize: 13)))]),
        body: cart.isEmpty ? _buildEmptyCart()
            : Column(children: [
                Expanded(child: ListView.builder(padding: const EdgeInsets.all(16), itemCount: cart.items.length,
                  itemBuilder: (ctx, i) => _buildCartItem(cart, i))),
                _buildCartFooter(cart),
              ]));
    });
  }

  Widget _buildCartItem(CartProvider cart, int index) {
    final item = cart.items[index];
    return Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppTheme.cardWhite, borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: Border.all(color: AppTheme.primaryGold.withValues(alpha: 0.12)), boxShadow: AppTheme.cardShadow),
      child: Row(children: [
        ClipRRect(borderRadius: BorderRadius.circular(8),
          child: AppImage(item.imageUrl, width: 70, height: 70)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(item.productName, style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.textDark), maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          Text(item.designCode, style: GoogleFonts.inter(fontSize: 12, color: AppTheme.primaryGold)),
          if (item.variationName != null) Text(item.variationName!, style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textLight)),
        ])),
        Column(children: [
          Row(children: [
            _qtyBtn(Icons.remove, () => cart.updateQuantity(index, item.quantity - 1)),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('${item.quantity}', style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600))),
            _qtyBtn(Icons.add, () => cart.updateQuantity(index, item.quantity + 1)),
          ]),
          const SizedBox(height: 8),
          GestureDetector(onTap: () => cart.removeFromCart(index), child: Text('Remove', style: GoogleFonts.inter(fontSize: 11, color: AppTheme.errorRed))),
        ]),
      ]));
  }

  Widget _qtyBtn(IconData icon, VoidCallback onTap) {
    return GestureDetector(onTap: onTap, child: Container(padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: AppTheme.paleGold.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.primaryGold.withValues(alpha: 0.3))),
      child: Icon(icon, size: 16, color: AppTheme.primaryGold)));
  }

  Widget _buildCartFooter(CartProvider cart) {
    return Container(padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppTheme.surfaceWhite,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, -4))]),
      child: SafeArea(child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('Total Items', style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textMedium)),
          Text('${cart.totalQuantity} ${cart.totalQuantity == 1 ? 'piece' : 'pieces'}', style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.textDark)),
        ]),
        const SizedBox(height: 16),
        SizedBox(width: double.infinity, height: 52, child: ElevatedButton(
          onPressed: () => Navigator.pushNamed(context, '/enquiry'),
          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryGold, foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium))),
          child: Text('SUBMIT ENQUIRY REQUEST', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 1.5)))),
      ])));
  }

  void _confirmClearCart(CartProvider cart) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Clear cart?', style: GoogleFonts.playfairDisplay(fontSize: 20, fontWeight: FontWeight.w600)),
        content: Text('This removes all designs from your enquiry cart.', style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textMedium)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textMedium))),
          TextButton(onPressed: () { Navigator.pop(ctx); cart.clearCart(); },
            child: Text('Clear All', style: GoogleFonts.inter(color: AppTheme.errorRed, fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }

  Widget _buildEmptyCart() {
    return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Container(padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: AppTheme.paleGold.withValues(alpha: 0.3), shape: BoxShape.circle),
        child: Icon(Icons.shopping_bag_outlined, size: 56, color: AppTheme.primaryGold.withValues(alpha: 0.5))),
      const SizedBox(height: 20),
      Text('Your Enquiry Cart is Empty', style: GoogleFonts.playfairDisplay(fontSize: 20, fontWeight: FontWeight.w600, color: AppTheme.textDark)),
      const SizedBox(height: 8),
      Text('Browse our collections and add\ndesigns to your enquiry cart', textAlign: TextAlign.center, style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textLight, height: 1.5)),
      const SizedBox(height: 24),
      ElevatedButton(onPressed: () => setState(() => _currentNavIndex = 1),
        style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryGold, foregroundColor: Colors.white),
        child: Text('Browse Catalog', style: GoogleFonts.inter(fontWeight: FontWeight.w600))),
    ]));
  }

  Widget _buildProfileTab() {
    return Scaffold(backgroundColor: AppTheme.backgroundCream,
      appBar: AppBar(title: Text('My Profile', style: GoogleFonts.playfairDisplay(fontSize: 22, fontWeight: FontWeight.w600)),
        backgroundColor: AppTheme.surfaceWhite, automaticallyImplyLeading: false),
      body: Consumer3<AuthService, SessionService, EnquiryService>(builder: (ctx, auth, session, enquiry, _) {
        final user = auth.currentUser;
        final sessionUser = user != null ? session.getUserByPhone(user.phone) : null;
        final userEnquiries = user != null ? enquiry.getByPhone(user.phone) : <dynamic>[];
        final remaining = sessionUser?.remainingSessionTime;
        final status = user != null ? session.getUserStatus(user.phone) : 'N/A';

        return SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(children: [
          // Profile Card
          Container(padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: AppTheme.cardWhite, borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
              border: Border.all(color: AppTheme.primaryGold.withValues(alpha: 0.15)), boxShadow: AppTheme.cardShadow),
            child: Row(children: [
              Container(width: 65, height: 65, decoration: BoxDecoration(shape: BoxShape.circle,
                gradient: auth.isAdmin ? const LinearGradient(colors: [Color(0xFFD4AF37), Color(0xFFB8860B)]) : AppTheme.goldGradient),
                child: Center(child: Text(
                  user != null && user.firstName.isNotEmpty ? user.firstName[0].toUpperCase() : (auth.isAdmin ? 'A' : 'U'),
                  style: GoogleFonts.playfairDisplay(fontSize: 28, fontWeight: FontWeight.w700, color: Colors.white)))),
              const SizedBox(width: 16),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(user?.displayName ?? (auth.isAdmin ? 'Admin' : 'User'),
                  style: GoogleFonts.playfairDisplay(fontSize: 18, fontWeight: FontWeight.w600, color: AppTheme.textDark)),
                const SizedBox(height: 4),
                Text(user?.phone ?? '', style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textLight)),
              ])),
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: auth.isAdmin ? AppTheme.primaryGold.withValues(alpha: 0.1) : AppTheme.accentEmerald.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20)),
                child: Text(auth.isAdmin ? 'Admin' : 'Active',
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600,
                    color: auth.isAdmin ? AppTheme.primaryGold : AppTheme.accentEmerald))),
            ])),
          const SizedBox(height: 16),

          // User Details Card (not for admin)
          if (!auth.isAdmin && sessionUser != null)
            Container(padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppTheme.cardWhite, borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                border: Border.all(color: AppTheme.primaryGold.withValues(alpha: 0.12)), boxShadow: AppTheme.cardShadow),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('My Details', style: GoogleFonts.playfairDisplay(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                _profileInfoRow(Icons.person_outline, 'First Name', sessionUser.firstName),
                _profileInfoRow(Icons.person_outline, 'Last Name', sessionUser.lastName),
                _profileInfoRow(Icons.phone_outlined, 'Phone', sessionUser.phone),
                _profileInfoRow(Icons.location_on_outlined, 'Address', sessionUser.address ?? 'Not provided'),
                _profileInfoRow(Icons.calendar_today_outlined, 'Registered', _formatProfileDate(sessionUser.createdAt)),
                if (sessionUser.lastLogin != null)
                  _profileInfoRow(Icons.login_outlined, 'Last Login', _formatProfileDate(sessionUser.lastLogin!)),
              ]),
            ),

          if (!auth.isAdmin && sessionUser != null)
            const SizedBox(height: 16),

          // Session Info Card
          if (!auth.isAdmin)
            Container(padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppTheme.cardWhite, borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                border: Border.all(color: status == 'Active' ? AppTheme.accentEmerald.withValues(alpha: 0.2) : AppTheme.errorRed.withValues(alpha: 0.2)),
                boxShadow: AppTheme.cardShadow),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.timer_outlined, color: status == 'Active' ? AppTheme.accentEmerald : AppTheme.errorRed, size: 20),
                  const SizedBox(width: 8),
                  Text('Session Info', style: GoogleFonts.playfairDisplay(fontSize: 16, fontWeight: FontWeight.w600)),
                ]),
                const SizedBox(height: 12),
                _profileInfoRow(Icons.verified_user_outlined, 'Status', status),
                if (remaining != null && status == 'Active')
                  _profileInfoRow(Icons.hourglass_bottom, 'Time Remaining', '${remaining.inHours}h ${remaining.inMinutes % 60}m'),
                if (sessionUser != null)
                  _profileInfoRow(Icons.schedule_outlined, 'Session Duration', '${sessionUser.sessionDurationHours} hours'),
              ]),
            ),

          const SizedBox(height: 16),

          // Stats Row
          if (!auth.isAdmin)
            Row(children: [
              Expanded(child: _profileStatCard('Enquiries', '${userEnquiries.length}', Icons.receipt_long, AppTheme.primaryGold)),
              const SizedBox(width: 12),
              Expanded(child: _profileStatCard('Cart Items', '${context.read<CartProvider>().itemCount}', Icons.shopping_cart, AppTheme.accentEmerald)),
            ]),

          if (!auth.isAdmin) const SizedBox(height: 16),

          // Menu Items
          if (auth.isAdmin)
            ...[
              _menuItem(Icons.add_a_photo_outlined, 'Add Product', 'Take a photo, type a name, save', () => Navigator.pushNamed(context, '/add-product')),
              _menuItem(Icons.upload_file_outlined, 'Import from Excel', 'Add many products with a CSV file', () => Navigator.pushNamed(context, '/import-products')),
              _menuItem(Icons.diamond_outlined, 'My Products', 'Edit, hide or delete', () => Navigator.pushNamed(context, '/manage-products')),
              _menuItem(Icons.admin_panel_settings, 'Admin Dashboard', 'Customers, enquiries & activity', () => Navigator.pushNamed(context, '/admin')),
            ],
          _menuItem(Icons.receipt_long_outlined, 'My Enquiries', 'View enquiry history (${userEnquiries.length})', () => Navigator.pushNamed(context, '/my-enquiries')),
          _menuItem(
            Icons.cloud_sync_outlined,
            'PC Sync Server (ngrok)',
            context.watch<SyncClient>().isConfigured
                ? context.watch<SyncClient>().serverUrl
                : 'Tap to connect your PC ngrok URL',
            () => showServerSyncDialog(context),
          ),
          _menuItem(Icons.help_outline, 'Help & Support', 'How it works & contact', _showHelp),
          _menuItem(Icons.info_outline, 'About Varso', 'App info & version', _showAbout),
          const SizedBox(height: 16),
          SizedBox(width: double.infinity, child: OutlinedButton.icon(
            onPressed: () {
              auth.signOut();
              Navigator.of(context).pushNamedAndRemoveUntil('/login', (r) => false);
            },
            icon: const Icon(Icons.logout, color: AppTheme.errorRed),
            label: Text('Sign Out', style: GoogleFonts.inter(color: AppTheme.errorRed, fontWeight: FontWeight.w600)),
            style: OutlinedButton.styleFrom(side: const BorderSide(color: AppTheme.errorRed), padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium))))),
        ]));
      }));
  }

  void _showHelp() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceWhite,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Help & Support', style: GoogleFonts.playfairDisplay(fontSize: 20, fontWeight: FontWeight.w600)),
          const SizedBox(height: 16),
          _helpRow(Icons.search, 'Browse the catalog and open any design for details.'),
          _helpRow(Icons.add_shopping_cart, 'Add designs to your enquiry cart with the quantity you need.'),
          _helpRow(Icons.send_outlined, 'Submit the enquiry; our team will contact you.'),
          _helpRow(Icons.timer_outlined, 'Access expired or blocked? Ask your Varso account manager to extend it.'),
        ]),
      ),
    );
  }

  Widget _helpRow(IconData icon, String text) {
    return Padding(padding: const EdgeInsets.only(bottom: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: AppTheme.primaryGold),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textMedium, height: 1.4))),
      ]));
  }

  void _showAbout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(AppConstants.appName, style: GoogleFonts.playfairDisplay(fontSize: 22, fontWeight: FontWeight.w600)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(AppConstants.appTagline, style: GoogleFonts.inter(fontSize: 14, color: AppTheme.primaryGold, fontWeight: FontWeight.w500)),
          const SizedBox(height: 12),
          Text('A private wholesale catalog for registered business partners.',
            style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textMedium, height: 1.5)),
          const SizedBox(height: 12),
          Text('Version ${AppConstants.appVersion}', style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textLight)),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Close', style: GoogleFonts.inter(color: AppTheme.primaryGold)))],
      ),
    );
  }

  Widget _profileInfoRow(IconData icon, String label, String value) {
    return Padding(padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        Icon(icon, size: 16, color: AppTheme.primaryGold.withValues(alpha: 0.7)),
        const SizedBox(width: 10),
        SizedBox(width: 125, child: Text(label, style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textLight))),
        Expanded(child: Text(value, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500, color: AppTheme.textDark))),
      ]));
  }

  Widget _profileStatCard(String label, String value, IconData icon, Color color) {
    return Container(padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: Border.all(color: color.withValues(alpha: 0.15))),
      child: Row(children: [
        Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, color: color, size: 18)),
        const SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: GoogleFonts.playfairDisplay(fontSize: 22, fontWeight: FontWeight.w700, color: AppTheme.textDark)),
          Text(label, style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textLight)),
        ]),
      ]));
  }

  String _formatProfileDate(DateTime date) {
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${date.day} ${months[date.month - 1]} ${date.year}, ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }

  Widget _menuItem(IconData icon, String title, String sub, VoidCallback onTap) {
    return Container(margin: const EdgeInsets.only(bottom: 8), child: Material(color: AppTheme.cardWhite, borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
      child: ListTile(onTap: onTap,
        leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: AppTheme.paleGold.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, color: AppTheme.primaryGold, size: 20)),
        title: Text(title, style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.textDark)),
        subtitle: Text(sub, style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textLight)),
        trailing: const Icon(Icons.chevron_right, color: AppTheme.textLight),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
          side: BorderSide(color: AppTheme.primaryGold.withValues(alpha: 0.08))))));
  }

  Widget _buildBottomNav() {
    return Container(decoration: BoxDecoration(color: AppTheme.surfaceWhite,
      boxShadow: [BoxShadow(color: AppTheme.primaryGold.withValues(alpha: 0.08), blurRadius: 12, offset: const Offset(0, -4))]),
      child: SafeArea(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          _navItem(0, Icons.home_outlined, Icons.home, 'Home'),
          _navItem(1, Icons.grid_view_outlined, Icons.grid_view, 'Catalog'),
          _navItem(2, Icons.shopping_bag_outlined, Icons.shopping_bag, 'Cart', badge: context.watch<CartProvider>().itemCount),
          _navItem(3, Icons.person_outline, Icons.person, 'Profile'),
        ]))));
  }

  Widget _navItem(int idx, IconData icon, IconData active, String label, {int badge = 0}) {
    final isActive = _currentNavIndex == idx;
    return GestureDetector(onTap: () => setState(() => _currentNavIndex = idx), behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(color: isActive ? AppTheme.primaryGold.withValues(alpha: 0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(AppTheme.radiusLarge)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Stack(clipBehavior: Clip.none, children: [
            Icon(isActive ? active : icon, color: isActive ? AppTheme.primaryGold : AppTheme.textLight, size: 24),
            if (badge > 0) Positioned(right: -8, top: -4, child: Container(padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(color: AppTheme.accentBurgundy, shape: BoxShape.circle),
              child: Text('$badge', style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700)))),
          ]),
          const SizedBox(height: 4),
          Text(label, style: GoogleFonts.inter(fontSize: 11, fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
            color: isActive ? AppTheme.primaryGold : AppTheme.textLight)),
        ])));
  }
}

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../services/auth_service.dart';
import '../../services/enquiry_service.dart';
import '../../services/session_service_local.dart';
import '../../services/cart_activity_service.dart';
import '../../services/mock_data_service.dart';
import '../../widgets/brand_logo.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});
  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    if (!context.watch<AuthService>().isAdmin) {
      return const Scaffold(body: Center(child: Text('Access denied')));
    }
    final isWide = MediaQuery.of(context).size.width > 800;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_scaffoldKey.currentState?.isDrawerOpen == true) {
          _scaffoldKey.currentState?.closeDrawer();
          return;
        }
        if (_selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
          return;
        }
        Navigator.of(context).pop();
      },
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: const Color(0xFFF5F1EB),
        body: Row(children: [
          if (isWide) _buildSidebar(isWide: true),
          Expanded(child: _getView()),
        ]),
        drawer: isWide ? null : Drawer(child: _buildSidebar(isWide: false)),
        appBar: isWide ? null : AppBar(
          title: Text('Admin Panel', style: GoogleFonts.playfairDisplay(fontSize: 20, fontWeight: FontWeight.w600)),
          backgroundColor: AppTheme.surfaceWhite),
      ),
    );
  }

  Widget _getView() {
    switch (_selectedIndex) {
      case 0: return _dashboardView();
      case 1: return _usersView();
      case 2: return _cartActivityView();
      case 3: return _enquiriesView();
      default: return _dashboardView();
    }
  }

  Widget _buildSidebar({required bool isWide}) {
    void closeDrawerIfNeeded() {
      if (!isWide && (_scaffoldKey.currentState?.isDrawerOpen ?? false)) {
        _scaffoldKey.currentState?.closeDrawer();
      }
    }

    return Container(width: 250, color: const Color(0xFF1A1A2E),
      child: Column(children: [
        const SizedBox(height: 40),
        Container(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const VarsoLogo(height: 38),
          const SizedBox(height: 6),
          Text('Admin Panel', style: GoogleFonts.inter(fontSize: 11, color: AppTheme.lightGold.withValues(alpha: 0.7), letterSpacing: 1)),
        ])),
        const SizedBox(height: 20),
        ListTile(
          leading: const Icon(Icons.diamond_outlined, color: AppTheme.primaryGold),
          title: Text('My Products', style: GoogleFonts.inter(fontSize: 14, color: Colors.white)),
          onTap: () {
            closeDrawerIfNeeded();
            Navigator.pushNamed(context, '/manage-products');
          },
        ),
        ListTile(
          leading: const Icon(Icons.photo_library_outlined, color: AppTheme.primaryGold),
          title: Text('Bulk Add Photos', style: GoogleFonts.inter(fontSize: 14, color: Colors.white)),
          onTap: () {
            closeDrawerIfNeeded();
            Navigator.pushNamed(context, '/bulk-add-products');
          },
        ),
        ListTile(
          leading: const Icon(Icons.upload_file_outlined, color: AppTheme.primaryGold),
          title: Text('Import CSV', style: GoogleFonts.inter(fontSize: 14, color: Colors.white)),
          onTap: () {
            closeDrawerIfNeeded();
            Navigator.pushNamed(context, '/import-products');
          },
        ),
        _sidebarItem(0, Icons.dashboard_outlined, 'Dashboard', onTap: closeDrawerIfNeeded),
        _sidebarItem(1, Icons.people_outlined, 'Users & Sessions', onTap: closeDrawerIfNeeded),
        _sidebarItem(2, Icons.shopping_cart_outlined, 'Cart Activity', onTap: closeDrawerIfNeeded),
        _sidebarItem(3, Icons.receipt_long_outlined, 'Enquiries', onTap: closeDrawerIfNeeded),
        const Spacer(),
        Padding(padding: const EdgeInsets.all(16), child: SizedBox(width: double.infinity,
          child: OutlinedButton.icon(onPressed: () {
            closeDrawerIfNeeded();
            Navigator.pop(context);
          },
            icon: const Icon(Icons.arrow_back, size: 16), label: const Text('Back to App'),
            style: OutlinedButton.styleFrom(foregroundColor: AppTheme.lightGold,
              side: BorderSide(color: AppTheme.lightGold.withValues(alpha: 0.3)),
              padding: const EdgeInsets.symmetric(vertical: 12))))),
        const SizedBox(height: 20),
      ]),
    );
  }

  Widget _sidebarItem(int index, IconData icon, String label, {VoidCallback? onTap}) {
    final isActive = _selectedIndex == index;
    return GestureDetector(onTap: () {
      onTap?.call();
      setState(() => _selectedIndex = index);
    },
      child: Container(margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isActive ? AppTheme.primaryGold.withValues(alpha: 0.15) : Colors.transparent,
          borderRadius: BorderRadius.circular(8)),
        child: Row(children: [
          Icon(icon, color: isActive ? AppTheme.primaryGold : Colors.white54, size: 20),
          const SizedBox(width: 12),
          Text(label, style: GoogleFonts.inter(fontSize: 14, fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
            color: isActive ? AppTheme.primaryGold : Colors.white70)),
        ])));
  }

  // ========== DASHBOARD VIEW ==========
  Widget _dashboardView() {
    return Consumer3<EnquiryService, SessionService, CartActivityService>(builder: (ctx, enquiry, session, cartActivity, _) {
      final products = MockDataService.getAllProducts();
      return SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Dashboard', style: GoogleFonts.playfairDisplay(fontSize: 28, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text('Overview of your jewelry catalog', style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textLight)),
        const SizedBox(height: 16),
        Wrap(spacing: 10, runSpacing: 10, children: [
          ElevatedButton.icon(
            onPressed: () => Navigator.pushNamed(context, '/bulk-add-products'),
            icon: const Icon(Icons.photo_library_outlined, size: 18),
            label: const Text('Bulk Add Photos'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryGold,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            ),
          ),
          OutlinedButton.icon(
            onPressed: () => Navigator.pushNamed(context, '/add-product'),
            icon: const Icon(Icons.add_a_photo_outlined, size: 18),
            label: const Text('Add Product'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.primaryGold,
              side: const BorderSide(color: AppTheme.primaryGold),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            ),
          ),
          OutlinedButton.icon(
            onPressed: () => Navigator.pushNamed(context, '/import-products'),
            icon: const Icon(Icons.upload_file_outlined, size: 18),
            label: const Text('Import CSV'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.primaryGold,
              side: const BorderSide(color: AppTheme.primaryGold),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            ),
          ),
        ]),
        const SizedBox(height: 20),
        LayoutBuilder(builder: (ctx, constraints) {
          final cols = constraints.maxWidth < 560 ? 2 : (constraints.maxWidth / 200).floor().clamp(2, 6);
          _statCardWidth = (constraints.maxWidth - 16 * (cols - 1)) / cols;
          return Wrap(spacing: 16, runSpacing: 16, children: [
          _statCard('Registered Users', '${session.totalUsers}', Icons.people, const Color(0xFF4A90D9)),
          _statCard('Active Sessions', '${session.activeUsers}', Icons.verified_user, AppTheme.accentEmerald),
          _statCard('Cart Activity', '${cartActivity.todayCount} today', Icons.shopping_cart, const Color(0xFFE67E22)),
          _statCard('Enquiries', '${enquiry.totalCount}', Icons.receipt_long, AppTheme.primaryGold),
          _statCard('Products', '${products.length}', Icons.diamond, const Color(0xFF9B59B6)),
          _statCard('Expired Sessions', '${session.expiredUsers}', Icons.timer_off, AppTheme.errorRed),
        ]);
        }),
        const SizedBox(height: 32),
        // Default session config
        Container(padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8)]),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.timer_outlined, color: AppTheme.primaryGold, size: 22),
              const SizedBox(width: 8),
              Text('Default Session Duration', style: GoogleFonts.playfairDisplay(fontSize: 18, fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 8),
            Text('Default duration for new users. Individual sessions can be overridden per user.',
              style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textLight)),
            const SizedBox(height: 4),
            Text('Current: ${session.defaultDurationLabel}',
              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.primaryGold)),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(value: session.defaultDurationHours,
              decoration: InputDecoration(labelText: 'Default Duration', labelStyle: GoogleFonts.inter(fontSize: 13),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8))),
              items: const [
                DropdownMenuItem(value: 1, child: Text('1 Hour')),
                DropdownMenuItem(value: 2, child: Text('2 Hours')),
                DropdownMenuItem(value: 6, child: Text('6 Hours')),
                DropdownMenuItem(value: 12, child: Text('12 Hours')),
                DropdownMenuItem(value: 24, child: Text('24 Hours')),
                DropdownMenuItem(value: 168, child: Text('7 Days')),
                DropdownMenuItem(value: 720, child: Text('30 Days')),
              ],
              onChanged: (v) {
                if (v != null) {
                  session.setDefaultDuration(v);
                  _showSnack('Default session duration updated');
                }
              }),
          ])),
      ]));
    });
  }

  // ========== USERS & SESSIONS VIEW ==========
  Widget _usersView() {
    return Consumer<SessionService>(builder: (ctx, session, _) {
      final users = session.registeredUsers;
      return Padding(padding: const EdgeInsets.all(24), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Users & Sessions', style: GoogleFonts.playfairDisplay(fontSize: 28, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Text('${users.length} registered users • Manage individual session durations',
          style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textLight)),
        const SizedBox(height: 24),
        if (users.isEmpty)
          Expanded(child: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.people_outline, size: 64, color: AppTheme.textLight.withValues(alpha: 0.4)),
            const SizedBox(height: 16),
            Text('No registered users yet', style: GoogleFonts.playfairDisplay(fontSize: 20, fontWeight: FontWeight.w600, color: AppTheme.textLight)),
          ])))
        else
          Expanded(child: ListView.builder(itemCount: users.length, itemBuilder: (ctx, i) {
            final user = users[i];
            final status = session.getUserStatus(user.phone);
            final remaining = user.remainingSessionTime;
            return Container(margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6)]),
              child: ExpansionTile(
                leading: CircleAvatar(backgroundColor: status == 'Active' ? const Color(0xFFD4EDDA) :
                  status == 'Expired' ? const Color(0xFFFFF3CD) : const Color(0xFFF8D7DA),
                  child: Text(user.firstName.isNotEmpty ? user.firstName[0].toUpperCase() : 'U',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 16,
                      color: status == 'Active' ? AppTheme.accentEmerald :
                        status == 'Expired' ? const Color(0xFF856404) : AppTheme.errorRed))),
                title: Text('${user.firstName} ${user.lastName}', style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Row(children: [
                  Flexible(child: Text(user.phone, style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textLight), overflow: TextOverflow.ellipsis)),
                  const SizedBox(width: 8),
                  _statusChip(status),
                ]),
                trailing: remaining != null && status == 'Active'
                  ? Text('${remaining.inHours}h ${remaining.inMinutes % 60}m left',
                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.accentEmerald))
                  : null,
                children: [
                  Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Divider(color: AppTheme.primaryGold.withValues(alpha: 0.12)),
                    const SizedBox(height: 8),
                    // User details
                    Row(children: [
                      Icon(Icons.location_on_outlined, size: 14, color: AppTheme.textLight),
                      const SizedBox(width: 6),
                      Expanded(child: Text(user.address ?? 'No address', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textMedium))),
                    ]),
                    const SizedBox(height: 4),
                    Row(children: [
                      Icon(Icons.calendar_today_outlined, size: 14, color: AppTheme.textLight),
                      const SizedBox(width: 6),
                      Text('Registered: ${_formatDate(user.createdAt)}', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textMedium)),
                    ]),
                    if (user.lastLogin != null) ...[
                      const SizedBox(height: 4),
                      Row(children: [
                        Icon(Icons.login_outlined, size: 14, color: AppTheme.textLight),
                        const SizedBox(width: 6),
                        Text('Last login: ${_formatDate(user.lastLogin!)}', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textMedium)),
                      ]),
                    ],
                    const SizedBox(height: 16),
                    // Session Duration Control
                    Text('Session Duration', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(child: DropdownButtonFormField<int>(
                        value: _clampDuration(user.sessionDurationHours),
                        decoration: InputDecoration(
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          isDense: true),
                        items: const [
                          DropdownMenuItem(value: 1, child: Text('1 Hour')),
                          DropdownMenuItem(value: 2, child: Text('2 Hours')),
                          DropdownMenuItem(value: 6, child: Text('6 Hours')),
                          DropdownMenuItem(value: 12, child: Text('12 Hours')),
                          DropdownMenuItem(value: 24, child: Text('1 Day')),
                          DropdownMenuItem(value: 48, child: Text('2 Days')),
                          DropdownMenuItem(value: 168, child: Text('7 Days')),
                          DropdownMenuItem(value: 720, child: Text('30 Days')),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            session.setUserDuration(user.phone, v);
                            _showSnack('Duration set to ${v}h for ${user.firstName}');
                          }
                        })),
                      const SizedBox(width: 12),
                      // Extend / Reset Session
                      ElevatedButton.icon(
                        onPressed: () {
                          session.extendSession(user.phone, user.sessionDurationHours);
                          _showSnack('Session extended for ${user.firstName}');
                        },
                        icon: const Icon(Icons.refresh, size: 16),
                        label: Text('Extend', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600)),
                        style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentEmerald, foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10))),
                    ]),
                    const SizedBox(height: 12),
                    // Block / Unblock
                    Row(children: [
                      if (user.isActive)
                        OutlinedButton.icon(
                          onPressed: () {
                            session.blockUser(user.phone);
                            _showSnack('${user.firstName} has been blocked');
                          },
                          icon: const Icon(Icons.block, size: 16, color: AppTheme.errorRed),
                          label: Text('Block User', style: GoogleFonts.inter(fontSize: 12, color: AppTheme.errorRed)),
                          style: OutlinedButton.styleFrom(side: const BorderSide(color: AppTheme.errorRed),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)))
                      else
                        ElevatedButton.icon(
                          onPressed: () {
                            session.unblockUser(user.phone);
                            _showSnack('${user.firstName} has been unblocked');
                          },
                          icon: const Icon(Icons.check_circle, size: 16),
                          label: Text('Unblock', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600)),
                          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryGold, foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8))),
                    ]),
                  ])),
                ],
              ),
            );
          })),
      ]));
    });
  }

  // ========== CART ACTIVITY VIEW ==========
  Widget _cartActivityView() {
    return Consumer<CartActivityService>(builder: (ctx, cartActivity, _) {
      return Padding(padding: const EdgeInsets.all(24), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Cart Activity', style: GoogleFonts.playfairDisplay(fontSize: 28, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Text('${cartActivity.totalCount} total actions • ${cartActivity.todayCount} today',
          style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textLight)),
        const SizedBox(height: 24),
        if (cartActivity.activities.isEmpty)
          Expanded(child: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.shopping_cart_outlined, size: 64, color: AppTheme.textLight.withValues(alpha: 0.4)),
            const SizedBox(height: 16),
            Text('No cart activity yet', style: GoogleFonts.playfairDisplay(fontSize: 20, fontWeight: FontWeight.w600, color: AppTheme.textLight)),
            const SizedBox(height: 8),
            Text('Activity will appear here when users add products to cart',
              style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textLight)),
          ])))
        else
          Expanded(child: ListView.builder(itemCount: cartActivity.activities.length, itemBuilder: (ctx, i) {
            final a = cartActivity.activities[i];
            final isAdd = a.action.contains('added');
            return Container(margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10),
                border: Border(left: BorderSide(
                  color: isAdd ? AppTheme.accentEmerald : AppTheme.errorRed, width: 3))),
              child: Row(children: [
                Container(width: 40, height: 40,
                  decoration: BoxDecoration(
                    color: (isAdd ? AppTheme.accentEmerald : AppTheme.errorRed).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8)),
                  child: Icon(isAdd ? Icons.add_shopping_cart : Icons.remove_shopping_cart,
                    color: isAdd ? AppTheme.accentEmerald : AppTheme.errorRed, size: 20)),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a.productName, style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 13)),
                  const SizedBox(height: 2),
                  Text('${a.userName} (${a.userPhone}) • ${a.action} x${a.quantity}',
                    style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textLight)),
                  if (a.designCode.isNotEmpty)
                    Text('Design: ${a.designCode}', style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textLight)),
                ])),
                Text(cartActivity.timeAgo(a.timestamp),
                  style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textLight, fontWeight: FontWeight.w500)),
              ]));
          })),
      ]));
    });
  }

  // ========== ENQUIRIES VIEW ==========
  Widget _enquiriesView() {
    return Consumer<EnquiryService>(builder: (ctx, enquiry, _) {
      return Padding(padding: const EdgeInsets.all(24), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Enquiries', style: GoogleFonts.playfairDisplay(fontSize: 28, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Text('${enquiry.totalCount} total • ${enquiry.pendingCount} pending',
          style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textLight)),
        const SizedBox(height: 24),
        if (enquiry.enquiries.isEmpty)
          Expanded(child: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.inbox_outlined, size: 64, color: AppTheme.textLight.withValues(alpha: 0.4)),
            const SizedBox(height: 16),
            Text('No enquiries yet', style: GoogleFonts.playfairDisplay(fontSize: 20, fontWeight: FontWeight.w600, color: AppTheme.textLight)),
          ])))
        else
          Expanded(child: ListView.builder(itemCount: enquiry.enquiries.length, itemBuilder: (ctx, i) {
            final e = enquiry.enquiries[i];
            return Container(margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: ExpansionTile(
                leading: CircleAvatar(backgroundColor: AppTheme.paleGold,
                  child: Text(e.userName.isNotEmpty ? e.userName[0].toUpperCase() : '#',
                    style: GoogleFonts.inter(color: AppTheme.darkGold, fontWeight: FontWeight.w600))),
                title: Text(e.id, style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Text('${e.userName} • ${e.items.length} items',
                  style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textLight)),
                trailing: DropdownButton<String>(
                  value: e.status, underline: const SizedBox(),
                  style: GoogleFonts.inter(fontSize: 12),
                  items: ['Pending', 'In Progress', 'Completed', 'Rejected']
                    .map((s) => DropdownMenuItem(value: s, child: Text(s, style: TextStyle(
                      color: s == 'Pending' ? const Color(0xFF856404) : s == 'Completed' ? AppTheme.accentEmerald : AppTheme.textMedium)))).toList(),
                  onChanged: (v) { if (v != null) enquiry.updateStatus(e.id, v); }),
                children: [
                  Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _infoRow(Icons.person_outline, '${e.userName} — ${e.businessName}'),
                    _infoRow(Icons.phone_outlined, e.userPhone),
                    _infoRow(Icons.schedule_outlined, e.timeline),
                    if (e.notes.isNotEmpty) _infoRow(Icons.notes_outlined, e.notes),
                    const SizedBox(height: 8),
                    Text('Items:', style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 13)),
                    ...e.items.map((item) => Padding(padding: const EdgeInsets.only(top: 4),
                      child: Row(children: [
                        const Icon(Icons.diamond_outlined, size: 12, color: AppTheme.primaryGold),
                        const SizedBox(width: 6),
                        Expanded(child: Text('${item['productName']} x${item['quantity']}',
                          style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textMedium))),
                      ]))),
                  ])),
                ],
              ),
            );
          })),
      ]));
    });
  }

  // ========== HELPERS ==========
  double _statCardWidth = 180;

  Widget _statCard(String title, String value, IconData icon, Color color) {
    return Container(width: _statCardWidth, padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8)]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, color: color, size: 20)),
        const SizedBox(height: 14),
        Text(value, style: GoogleFonts.playfairDisplay(fontSize: 26, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(title, style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textLight)),
      ]));
  }

  Widget _statusChip(String status) {
    Color bg, fg;
    switch (status) {
      case 'Active': bg = const Color(0xFFD4EDDA); fg = AppTheme.accentEmerald; break;
      case 'Expired': bg = const Color(0xFFFFF3CD); fg = const Color(0xFF856404); break;
      case 'Blocked': bg = const Color(0xFFF8D7DA); fg = AppTheme.errorRed; break;
      default: bg = const Color(0xFFF5F5F5); fg = AppTheme.textLight;
    }
    return Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Text(status, style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: fg)));
  }

  Widget _infoRow(IconData icon, String text) {
    return Padding(padding: const EdgeInsets.only(bottom: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 14, color: AppTheme.textLight),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textMedium))),
      ]));
  }

  int _clampDuration(int hours) {
    const valid = [1, 2, 6, 12, 24, 48, 168, 720];
    if (valid.contains(hours)) return hours;
    return valid.reduce((a, b) => (a - hours).abs() < (b - hours).abs() ? a : b);
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
      content: Text(msg, style: GoogleFonts.inter()),
      backgroundColor: AppTheme.accentEmerald, behavior: SnackBarBehavior.floating));
  }
}

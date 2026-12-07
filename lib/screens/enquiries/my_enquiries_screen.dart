import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../services/enquiry_service.dart';
import '../../services/auth_service.dart';

class MyEnquiriesScreen extends StatelessWidget {
  const MyEnquiriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthService>();
    final phone = auth.currentUser?.phone ?? '';

    return Scaffold(
      backgroundColor: AppTheme.backgroundCream,
      appBar: AppBar(
        title: Text('My Enquiries', style: GoogleFonts.playfairDisplay(fontSize: 20, fontWeight: FontWeight.w600)),
        backgroundColor: AppTheme.surfaceWhite,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios, size: 20), onPressed: () => Navigator.pop(context)),
      ),
      body: Consumer<EnquiryService>(builder: (ctx, enquiryService, _) {
        // Get enquiries for this user (admin sees all)
        final enquiries = auth.isAdmin
            ? enquiryService.enquiries
            : enquiryService.getByPhone(phone);

        if (enquiries.isEmpty) {
          return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(color: AppTheme.paleGold.withValues(alpha: 0.3), shape: BoxShape.circle),
              child: Icon(Icons.inbox_outlined, size: 56, color: AppTheme.primaryGold.withValues(alpha: 0.5))),
            const SizedBox(height: 20),
            Text('No Enquiries Yet', style: GoogleFonts.playfairDisplay(fontSize: 22, fontWeight: FontWeight.w600, color: AppTheme.textDark)),
            const SizedBox(height: 8),
            Text('Your submitted enquiries will\nappear here', textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textLight, height: 1.5)),
            const SizedBox(height: 24),
            ElevatedButton(onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryGold, foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12)),
              child: Text('Browse Catalog', style: GoogleFonts.inter(fontWeight: FontWeight.w600))),
          ]));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: enquiries.length,
          itemBuilder: (ctx, i) {
            final e = enquiries[i];
            return _EnquiryCard(enquiry: e);
          },
        );
      }),
    );
  }
}

class _EnquiryCard extends StatelessWidget {
  final EnquiryModel enquiry;
  const _EnquiryCard({required this.enquiry});

  Color _statusColor(String status) {
    switch (status) {
      case 'Pending': return const Color(0xFFE67E22);
      case 'In Progress': return const Color(0xFF3498DB);
      case 'Completed': return AppTheme.accentEmerald;
      case 'Rejected': return AppTheme.errorRed;
      default: return AppTheme.textLight;
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'Pending': return Icons.schedule;
      case 'In Progress': return Icons.sync;
      case 'Completed': return Icons.check_circle;
      case 'Rejected': return Icons.cancel;
      default: return Icons.info_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppTheme.cardWhite,
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        border: Border.all(color: AppTheme.primaryGold.withValues(alpha: 0.12)),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Header
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.paleGold.withValues(alpha: 0.3),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
          ),
          child: Row(children: [
            Container(padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: _statusColor(enquiry.status).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
              child: Icon(_statusIcon(enquiry.status), color: _statusColor(enquiry.status), size: 20)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(enquiry.id, style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textDark)),
              const SizedBox(height: 2),
              Text(_formatDate(enquiry.createdAt), style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textLight)),
            ])),
            Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: _statusColor(enquiry.status).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, color: _statusColor(enquiry.status))),
                const SizedBox(width: 6),
                Text(enquiry.status, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: _statusColor(enquiry.status))),
              ])),
          ]),
        ),
        // Business info
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: Row(children: [
          Icon(Icons.business_outlined, size: 14, color: AppTheme.textLight),
          const SizedBox(width: 6),
          Text(enquiry.businessName.isNotEmpty ? enquiry.businessName : 'N/A',
            style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textMedium)),
          const Spacer(),
          Icon(Icons.schedule_outlined, size: 14, color: AppTheme.textLight),
          const SizedBox(width: 6),
          Text(enquiry.timeline, style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textMedium)),
        ])),
        // Notes
        if (enquiry.notes.isNotEmpty)
          Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.notes_outlined, size: 14, color: AppTheme.textLight),
              const SizedBox(width: 6),
              Expanded(child: Text(enquiry.notes, style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textLight, fontStyle: FontStyle.italic))),
            ])),
        // Items
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: Row(children: [
          Text('Items', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textDark)),
          const SizedBox(width: 8),
          Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: AppTheme.primaryGold.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
            child: Text('${enquiry.items.length}', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.darkGold))),
        ])),
        Divider(color: AppTheme.primaryGold.withValues(alpha: 0.08), height: 1, indent: 16, endIndent: 16),
        // Item list
        ...enquiry.items.map((item) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(children: [
            Container(width: 36, height: 36,
              decoration: BoxDecoration(color: AppTheme.paleGold.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(6)),
              child: const Icon(Icons.diamond_outlined, color: AppTheme.primaryGold, size: 16)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item['productName'] ?? 'Product', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500, color: AppTheme.textDark),
                maxLines: 1, overflow: TextOverflow.ellipsis),
              if (item['designCode'] != null && (item['designCode'] as String).isNotEmpty)
                Text('Code: ${item['designCode']}', style: GoogleFonts.inter(fontSize: 11, color: AppTheme.primaryGold)),
            ])),
            Text('x${item['quantity'] ?? 1}', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.darkGold)),
          ]),
        )),
        const SizedBox(height: 12),
      ]),
    );
  }

  String _formatDate(DateTime date) {
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${date.day} ${months[date.month - 1]} ${date.year}, ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }
}

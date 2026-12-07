import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/cart_provider.dart';
import '../../services/enquiry_service.dart';
import '../../services/auth_service.dart';

class EnquiryScreen extends StatefulWidget {
  const EnquiryScreen({super.key});
  @override
  State<EnquiryScreen> createState() => _EnquiryScreenState();
}

class _EnquiryScreenState extends State<EnquiryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _businessCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String _timeline = 'Standard (7-14 days)';
  bool _isSubmitting = false;
  bool _isSubmitted = false;
  String _enquiryId = '';

  @override
  void initState() {
    super.initState();
    // Pre-fill from auth
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = context.read<AuthService>();
      _nameCtrl.text = auth.currentUser?.name ?? '';
      _businessCtrl.text = auth.currentUser?.businessName ?? '';
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _businessCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _submit() async {
    if (!_formKey.currentState!.validate()) return;

    // Double-check required fields are not empty
    final name = _nameCtrl.text.trim();
    final business = _businessCtrl.text.trim();
    if (name.isEmpty || business.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Please fill in all required fields', style: GoogleFonts.inter()),
        backgroundColor: AppTheme.errorRed, behavior: SnackBarBehavior.floating));
      return;
    }

    setState(() => _isSubmitting = true);

    final cart = context.read<CartProvider>();
    final auth = context.read<AuthService>();
    final enquiryService = context.read<EnquiryService>();

    // Save enquiry
    final id = await enquiryService.submitEnquiry(
      userName: name,
      userPhone: auth.currentUser?.phone ?? '',
      businessName: business,
      timeline: _timeline,
      notes: _notesCtrl.text.trim(),
      items: cart.toMapList(),
    );

    // Clear the cart
    cart.clearCart();

    if (mounted) {
      setState(() {
        _isSubmitting = false;
        _isSubmitted = true;
        _enquiryId = id;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isSubmitted) return _buildSuccess();

    final cart = context.read<CartProvider>();

    return Scaffold(
      backgroundColor: AppTheme.backgroundCream,
      appBar: AppBar(title: Text('Submit Enquiry', style: GoogleFonts.playfairDisplay(fontSize: 20, fontWeight: FontWeight.w600)),
        backgroundColor: AppTheme.surfaceWhite,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios, size: 20), onPressed: () => Navigator.pop(context))),
      body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: Form(key: _formKey, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Order Summary
        Container(padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppTheme.cardWhite, borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
            border: Border.all(color: AppTheme.primaryGold.withValues(alpha: 0.15))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Order Summary', style: GoogleFonts.playfairDisplay(fontSize: 17, fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('Total Items', style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textMedium)),
              Text('${cart.totalQuantity} ${cart.totalQuantity == 1 ? 'piece' : 'pieces'}', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('Unique Designs', style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textMedium)),
              Text('${cart.itemCount}', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 12),
            Divider(color: AppTheme.primaryGold.withValues(alpha: 0.12)),
            ...cart.items.map((item) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Expanded(child: Text('${item.productName}${item.variationName != null ? ' (${item.variationName})' : ''}',
                  style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textMedium), maxLines: 1, overflow: TextOverflow.ellipsis)),
                Text('x${item.quantity}', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.primaryGold)),
              ]))),
          ])),
        const SizedBox(height: 20),
        // Business Details
        Text('Business Details', style: GoogleFonts.playfairDisplay(fontSize: 17, fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        _field('Contact Name', _nameCtrl, 'Enter your name', validator: (v) => (v == null || v.trim().isEmpty) ? 'Contact name is required' : null),
        const SizedBox(height: 12),
        _field('Business Name', _businessCtrl, 'Enter business name', validator: (v) => (v == null || v.trim().isEmpty) ? 'Business name is required' : null),
        const SizedBox(height: 20),
        // Delivery Timeline
        Text('Delivery Timeline', style: GoogleFonts.playfairDisplay(fontSize: 17, fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        Container(decoration: BoxDecoration(color: AppTheme.surfaceWhite, borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
          border: Border.all(color: AppTheme.primaryGold.withValues(alpha: 0.3))),
          child: DropdownButtonFormField<String>(value: _timeline,
            decoration: const InputDecoration(border: InputBorder.none, contentPadding: EdgeInsets.symmetric(horizontal: 16)),
            items: ['Urgent (1-3 days)', 'Standard (7-14 days)', 'Flexible (15-30 days)', 'Custom timeline']
              .map((t) => DropdownMenuItem(value: t, child: Text(t, style: GoogleFonts.inter(fontSize: 14)))).toList(),
            onChanged: (v) => setState(() => _timeline = v!))),
        const SizedBox(height: 20),
        // Additional Notes
        Text('Additional Notes', style: GoogleFonts.playfairDisplay(fontSize: 17, fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        TextFormField(controller: _notesCtrl, maxLines: 4,
          style: GoogleFonts.inter(fontSize: 14),
          decoration: InputDecoration(hintText: 'Add special requirements, customization needs, etc.',
            hintStyle: GoogleFonts.inter(fontSize: 13, color: AppTheme.textLight),
            filled: true, fillColor: AppTheme.surfaceWhite)),
        const SizedBox(height: 28),
        // Submit Button
        SizedBox(width: double.infinity, height: 52, child: ElevatedButton(
          onPressed: _isSubmitting ? null : _submit,
          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryGold, foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium))),
          child: _isSubmitting
              ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Text('SUBMIT ENQUIRY', style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 2)))),
        const SizedBox(height: 40),
      ]))),
    );
  }

  Widget _field(String label, TextEditingController ctrl, String hint, {String? Function(String?)? validator}) {
    return TextFormField(controller: ctrl, validator: validator, autovalidateMode: AutovalidateMode.onUserInteraction,
      style: GoogleFonts.inter(fontSize: 14),
      decoration: InputDecoration(labelText: label, hintText: hint,
        labelStyle: GoogleFonts.inter(fontSize: 13, color: AppTheme.primaryGold),
        hintStyle: GoogleFonts.inter(fontSize: 13, color: AppTheme.textLight),
        filled: true, fillColor: AppTheme.surfaceWhite));
  }

  Widget _buildSuccess() {
    return Scaffold(backgroundColor: AppTheme.backgroundCream,
      body: Center(child: Padding(padding: const EdgeInsets.all(32), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(width: 100, height: 100, decoration: const BoxDecoration(shape: BoxShape.circle,
          gradient: LinearGradient(colors: [Color(0xFF2D6A4F), Color(0xFF40916C)])),
          child: const Icon(Icons.check, size: 50, color: Colors.white)),
        const SizedBox(height: 28),
        Text('Enquiry Submitted!', style: GoogleFonts.playfairDisplay(fontSize: 26, fontWeight: FontWeight.w600, color: AppTheme.textDark)),
        const SizedBox(height: 12),
        Text('Your enquiry has been submitted successfully.\nOur team will review and get back to you shortly.',
          textAlign: TextAlign.center, style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textMedium, height: 1.6)),
        const SizedBox(height: 12),
        Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(color: AppTheme.paleGold.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(8)),
          child: Text('Reference: $_enquiryId',
            style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.darkGold, letterSpacing: 1))),
        const SizedBox(height: 32),
        SizedBox(width: double.infinity, child: ElevatedButton(
          onPressed: () => Navigator.pushNamedAndRemoveUntil(context, '/home', (r) => false),
          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryGold, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
          child: Text('Back to Home', style: GoogleFonts.inter(fontWeight: FontWeight.w600)))),
      ]))));
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../services/session_service_local.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});
  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  String _countryCode = '+91';
  bool _isSubmitting = false;
  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _fadeAnim = Tween<double>(begin: 0, end: 1).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _animController.forward();
  }

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _animController.dispose();
    super.dispose();
  }

  void _signup() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    final phoneNumber = '$_countryCode${_phoneCtrl.text}';
    final session = context.read<SessionService>();

    // Check if already registered
    if (session.isRegistered(phoneNumber)) {
      setState(() => _isSubmitting = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('This number is already registered. Please login.', style: GoogleFonts.inter()),
          backgroundColor: AppTheme.errorRed, behavior: SnackBarBehavior.floating));
      }
      return;
    }

    // Register user
    await session.registerUser(
      phone: phoneNumber,
      firstName: _firstNameCtrl.text.trim(),
      lastName: _lastNameCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
    );

    setState(() => _isSubmitting = false);

    if (mounted) {
      // Show success and redirect to login
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF252540),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 70, height: 70,
              decoration: const BoxDecoration(shape: BoxShape.circle,
                gradient: LinearGradient(colors: [Color(0xFF2D6A4F), Color(0xFF40916C)])),
              child: const Icon(Icons.check, size: 36, color: Colors.white)),
            const SizedBox(height: 20),
            Text('Registration Successful!', style: GoogleFonts.playfairDisplay(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.white)),
            const SizedBox(height: 12),
            Text('Your account has been created.\nPlease login with your phone number.',
              textAlign: TextAlign.center, style: GoogleFonts.inter(fontSize: 13, color: Colors.white70, height: 1.5)),
            const SizedBox(height: 24),
            SizedBox(width: double.infinity, child: ElevatedButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).pushReplacementNamed('/login');
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryGold, foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              child: Text('GO TO LOGIN', style: GoogleFonts.inter(fontWeight: FontWeight.w600, letterSpacing: 1)))),
          ]),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity, height: double.infinity,
        decoration: const BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [Color(0xFF1A1A2E), Color(0xFF16213E)])),
        child: SafeArea(
          child: FadeTransition(opacity: _fadeAnim,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(children: [
                const SizedBox(height: 40),
                // Logo
                Container(width: 70, height: 70,
                  decoration: BoxDecoration(shape: BoxShape.circle, gradient: AppTheme.goldGradient,
                    boxShadow: [BoxShadow(color: AppTheme.primaryGold.withValues(alpha: 0.3), blurRadius: 20)]),
                  child: const Icon(Icons.diamond, size: 34, color: Colors.white)),
                const SizedBox(height: 20),
                Text('VARSO', style: GoogleFonts.playfairDisplay(fontSize: 28, fontWeight: FontWeight.w700, color: AppTheme.primaryGold, letterSpacing: 8)),
                const SizedBox(height: 8),
                Text('Create Your Account', style: GoogleFonts.inter(fontSize: 13, color: AppTheme.lightGold.withValues(alpha: 0.6), letterSpacing: 2)),
                const SizedBox(height: 40),
                // Signup Form
                Container(padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(color: const Color(0xFF252540),
                    borderRadius: BorderRadius.circular(AppTheme.radiusXLarge),
                    border: Border.all(color: AppTheme.primaryGold.withValues(alpha: 0.15)),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 20, offset: const Offset(0, 8))]),
                  child: Form(key: _formKey, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Sign Up', style: GoogleFonts.playfairDisplay(fontSize: 22, fontWeight: FontWeight.w600, color: Colors.white)),
                    const SizedBox(height: 6),
                    Text('Fill in your details to register', style: GoogleFonts.inter(fontSize: 12, color: Colors.white54)),
                    const SizedBox(height: 24),
                    // First Name & Last Name
                    Row(children: [
                      Expanded(child: _buildField('First Name', _firstNameCtrl, 'John',
                        validator: (v) => v!.isEmpty ? 'Required' : null, icon: Icons.person_outline)),
                      const SizedBox(width: 12),
                      Expanded(child: _buildField('Last Name', _lastNameCtrl, 'Doe',
                        validator: (v) => v!.isEmpty ? 'Required' : null, icon: Icons.person_outline)),
                    ]),
                    const SizedBox(height: 16),
                    // Address
                    _buildField('Address', _addressCtrl, 'Enter your address',
                      validator: (v) => v!.isEmpty ? 'Required' : null, icon: Icons.location_on_outlined),
                    const SizedBox(height: 16),
                    // Phone Number
                    Text('Mobile Number', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500, color: AppTheme.lightGold)),
                    const SizedBox(height: 8),
                    Row(children: [
                      Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                        decoration: BoxDecoration(color: const Color(0xFF1A1A2E),
                          borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                          border: Border.all(color: AppTheme.primaryGold.withValues(alpha: 0.3))),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(value: _countryCode, dropdownColor: const Color(0xFF252540),
                            style: GoogleFonts.inter(color: Colors.white, fontSize: 15),
                            icon: Icon(Icons.keyboard_arrow_down, color: AppTheme.primaryGold.withValues(alpha: 0.5), size: 18),
                            items: ['+91', '+1', '+44', '+971'].map((code) => DropdownMenuItem(value: code, child: Text(code))).toList(),
                            onChanged: (val) => setState(() => _countryCode = val!)))),
                      const SizedBox(width: 12),
                      Expanded(child: TextFormField(controller: _phoneCtrl, keyboardType: TextInputType.phone, autovalidateMode: AutovalidateMode.onUserInteraction,
                        style: GoogleFonts.inter(color: Colors.white, fontSize: 16, letterSpacing: 1),
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                        decoration: InputDecoration(filled: true, fillColor: const Color(0xFF1A1A2E),
                          hintText: '9876543210', hintStyle: GoogleFonts.inter(color: Colors.white24, fontSize: 14, letterSpacing: 0),
                          prefixIcon: Icon(Icons.phone_android, color: AppTheme.primaryGold.withValues(alpha: 0.5)),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                            borderSide: BorderSide(color: AppTheme.primaryGold.withValues(alpha: 0.3))),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                            borderSide: BorderSide(color: AppTheme.primaryGold.withValues(alpha: 0.3))),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                            borderSide: const BorderSide(color: AppTheme.primaryGold, width: 2))),
                        validator: (val) {
                          if (val == null || val.isEmpty) return 'Required';
                          if (val.length < 10) return 'Enter 10 digits';
                          return null;
                        })),
                    ]),
                    const SizedBox(height: 28),
                    // Submit Button
                    SizedBox(width: double.infinity, height: 52,
                      child: ElevatedButton(
                        onPressed: _isSubmitting ? null : _signup,
                        style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryGold, foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium)), elevation: 0),
                        child: _isSubmitting
                            ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : Text('SIGN UP', style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 2)))),
                  ])),
                ),
                const SizedBox(height: 20),
                // Already have account
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('Already registered? ', style: GoogleFonts.inter(fontSize: 13, color: Colors.white38)),
                  GestureDetector(
                    onTap: () => Navigator.pushReplacementNamed(context, '/login'),
                    child: Text('Login', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.primaryGold))),
                ]),
                const SizedBox(height: 40),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildField(String label, TextEditingController ctrl, String hint,
      {String? Function(String?)? validator, IconData? icon}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500, color: AppTheme.lightGold)),
      const SizedBox(height: 8),
      TextFormField(controller: ctrl, validator: validator, autovalidateMode: AutovalidateMode.onUserInteraction,
        style: GoogleFonts.inter(color: Colors.white, fontSize: 14),
        decoration: InputDecoration(filled: true, fillColor: const Color(0xFF1A1A2E),
          hintText: hint, hintStyle: GoogleFonts.inter(color: Colors.white24, fontSize: 13),
          prefixIcon: icon != null ? Icon(icon, color: AppTheme.primaryGold.withValues(alpha: 0.5), size: 18) : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
            borderSide: BorderSide(color: AppTheme.primaryGold.withValues(alpha: 0.3))),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
            borderSide: BorderSide(color: AppTheme.primaryGold.withValues(alpha: 0.3))),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
            borderSide: const BorderSide(color: AppTheme.primaryGold, width: 2)))),
    ]);
  }
}

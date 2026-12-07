import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../config/constants.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../services/auth_service.dart';
import '../../services/session_service_local.dart';
import '../../services/sync_client.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/server_sync_dialog.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  final _phoneController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  String _countryCode = '+91';
  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  String? _sessionError;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _fadeAnim = Tween<double>(begin: 0, end: 1).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _animController.forward();
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _animController.dispose();
    super.dispose();
  }

  Future<void> _sendOTP() async {
    if (!_formKey.currentState!.validate()) return;

    final phoneNumber = '$_countryCode${_phoneController.text}';
    final auth = context.read<AuthService>();
    final session = context.read<SessionService>();
    auth.clearError();
    setState(() => _sessionError = null);

    // Refresh users/sessions from PC sync server when configured.
    if (SyncClient.instance.isConfigured) {
      await session.syncFromServer();
      if (!mounted) return;
    }

    // Debug-only demo admin skips the registered-user and session checks
    final isDemoAdmin = AppConstants.demoLoginEnabled && phoneNumber == AppConstants.demoAdminPhone;

    // Check if user is registered
    if (!isDemoAdmin && !session.isRegistered(phoneNumber)) {
      setState(() => _sessionError = 'This number is not registered. Please sign up first.');
      return;
    }

    // Check if session is valid (not expired/blocked)
    final userStatus = session.getUserStatus(phoneNumber);
    if (userStatus == 'Blocked') {
      setState(() => _sessionError = 'Your account has been blocked. Contact admin.');
      return;
    }
    if (userStatus == 'Expired') {
      setState(() => _sessionError = 'Your session has expired. Contact admin to extend your access.');
      return;
    }

    await auth.sendOTP(phoneNumber);
    if (mounted && auth.errorMessage == null) {
      Navigator.of(context).pushNamed('/otp', arguments: {'phone': phoneNumber, 'mode': 'login'});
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
                const SizedBox(height: 60),
                // Logo
                const VarsoLogo(width: 240),
                const SizedBox(height: 48),
                // Login Form
                Container(padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(color: const Color(0xFF252540),
                    borderRadius: BorderRadius.circular(AppTheme.radiusXLarge),
                    border: Border.all(color: AppTheme.primaryGold.withValues(alpha: 0.15)),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 20, offset: const Offset(0, 8))]),
                  child: Form(key: _formKey, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Welcome Back', style: GoogleFonts.playfairDisplay(fontSize: 24, fontWeight: FontWeight.w600, color: Colors.white)),
                    const SizedBox(height: 8),
                    Text('Enter your registered mobile number to receive OTP',
                      style: GoogleFonts.inter(fontSize: 13, color: Colors.white.withValues(alpha: 0.5))),
                    const SizedBox(height: 28),
                    Text('Mobile Number', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500, color: AppTheme.lightGold)),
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
                      Expanded(child: TextFormField(controller: _phoneController, keyboardType: TextInputType.phone, autovalidateMode: AutovalidateMode.onUserInteraction,
                        style: GoogleFonts.inter(color: Colors.white, fontSize: 16, letterSpacing: 1),
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                        decoration: InputDecoration(filled: true, fillColor: const Color(0xFF1A1A2E),
                          hintText: '9876543210', hintStyle: GoogleFonts.inter(color: Colors.white.withValues(alpha: 0.2), fontSize: 14, letterSpacing: 0),
                          prefixIcon: Icon(Icons.phone_android, color: AppTheme.primaryGold.withValues(alpha: 0.5)),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                            borderSide: BorderSide(color: AppTheme.primaryGold.withValues(alpha: 0.3))),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                            borderSide: BorderSide(color: AppTheme.primaryGold.withValues(alpha: 0.3))),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                            borderSide: const BorderSide(color: AppTheme.primaryGold, width: 2))),
                        validator: (val) {
                          if (val == null || val.isEmpty) return 'Please enter mobile number';
                          if (val.length < 10) return 'Enter valid 10-digit number';
                          return null;
                        })),
                    ]),
                    // Session error
                    if (_sessionError != null)
                      Padding(padding: const EdgeInsets.only(top: 12),
                        child: Container(padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: AppTheme.errorRed.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8), border: Border.all(color: AppTheme.errorRed.withValues(alpha: 0.3))),
                          child: Row(children: [
                            const Icon(Icons.error_outline, color: AppTheme.errorRed, size: 18),
                            const SizedBox(width: 8),
                            Expanded(child: Text(_sessionError!, style: GoogleFonts.inter(fontSize: 12, color: AppTheme.errorRed))),
                          ]))),
                    // Firebase error
                    Consumer<AuthService>(builder: (ctx, auth, _) {
                      if (auth.errorMessage == null) return const SizedBox();
                      return Padding(padding: const EdgeInsets.only(top: 12),
                        child: Container(padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: AppTheme.errorRed.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8), border: Border.all(color: AppTheme.errorRed.withValues(alpha: 0.3))),
                          child: Row(children: [
                            const Icon(Icons.error_outline, color: AppTheme.errorRed, size: 18),
                            const SizedBox(width: 8),
                            Expanded(child: Text(auth.errorMessage!, style: GoogleFonts.inter(fontSize: 12, color: AppTheme.errorRed))),
                          ])));
                    }),
                    const SizedBox(height: 28),
                    // Send OTP Button
                    Consumer<AuthService>(builder: (ctx, auth, _) {
                      return SizedBox(width: double.infinity, height: 52,
                        child: ElevatedButton(
                          onPressed: auth.isLoading ? null : _sendOTP,
                          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryGold, foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium)), elevation: 0),
                          child: auth.isLoading
                              ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : Text('SEND OTP', style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 2))));
                    }),
                  ])),
                ),
                const SizedBox(height: 24),
                // Sign up link
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('New user? ', style: GoogleFonts.inter(fontSize: 13, color: Colors.white38)),
                  GestureDetector(
                    onTap: () => Navigator.pushNamed(context, '/signup'),
                    child: Text('Sign Up', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.primaryGold))),
                ]),
                const SizedBox(height: 12),
                Text('This app is exclusively for registered\nwholesale business partners',
                  textAlign: TextAlign.center, style: GoogleFonts.inter(fontSize: 12, color: Colors.white.withValues(alpha: 0.3), height: 1.5)),
                const SizedBox(height: 16),
                Consumer<SyncClient>(
                  builder: (ctx, sync, _) => TextButton.icon(
                    onPressed: () => showServerSyncDialog(context),
                    icon: Icon(
                      sync.isConnected ? Icons.cloud_done_outlined : Icons.sync_outlined,
                      size: 16,
                      color: sync.isConnected ? AppTheme.accentEmerald : AppTheme.lightGold,
                    ),
                    label: Text(
                      sync.isConfigured
                          ? (sync.isConnected ? 'PC Server Connected' : 'PC Server Configured (Tap to Sync)')
                          : 'Connect PC Server (ngrok)',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: sync.isConnected ? AppTheme.accentEmerald : AppTheme.lightGold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 32),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

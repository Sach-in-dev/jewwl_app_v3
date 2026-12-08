import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../services/auth_service.dart';
import '../../services/session_service_local.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key});
  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> with TickerProviderStateMixin {
  final _otpController = TextEditingController();
  final _otpFocus = FocusNode();
  bool _isVerified = false;
  int _resendTimer = 30;
  bool _canResend = false;
  bool _didAutofillOtp = false;
  bool _suppressControllerNotify = false;
  late AnimationController _timerController;

  @override
  void initState() {
    super.initState();
    _startResendTimer();
    _otpController.addListener(() {
      if (mounted && !_suppressControllerNotify) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _otpFocus.requestFocus();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didAutofillOtp) {
      _didAutofillOtp = true;
      _suppressControllerNotify = true;
      _autofillOtpForPhone();
      _suppressControllerNotify = false;
    }
  }

  String _extractPhoneNumber() {
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map) {
      return (args['phone'] ?? '').toString();
    } else if (args is String) {
      return args;
    }
    return '';
  }

  void _autofillOtpForPhone() {
    final normalized = _extractPhoneNumber().replaceAll(RegExp(r'[\s\-]'), '');
    final otp = normalized == AppConstants.demoAdminPhone
        ? AppConstants.demoAdminOtp
        : AppConstants.demoUserOtp;
    _otpController.value = TextEditingValue(
      text: otp,
      selection: TextSelection.collapsed(offset: otp.length),
    );
  }

  void _startResendTimer() {
    _resendTimer = 30;
    _canResend = false;
    _timerController = AnimationController(vsync: this, duration: const Duration(seconds: 30));
    _timerController.addListener(() {
      if (mounted) {
        setState(() {
          _resendTimer = (30 * (1 - _timerController.value)).round();
          if (_resendTimer <= 0) _canResend = true;
        });
      }
    });
    _timerController.forward();
  }

  @override
  void dispose() {
    _otpController.dispose();
    _otpFocus.dispose();
    _timerController.dispose();
    super.dispose();
  }

  void _verifyOTP(String otp) async {
    if (otp.length != 6) return;

    final auth = context.read<AuthService>();
    final session = context.read<SessionService>();
    final phoneNumber = _extractPhoneNumber();

    final success = await auth.verifyOTP(otp);
    if (mounted && !success) {
      _otpController.clear();
      _otpFocus.requestFocus();
    }

    if (mounted && success) {
      // Start session for logged-in user
      if (!auth.isAdmin) {
        await session.startSession(phoneNumber);
        final user = session.getUserByPhone(phoneNumber);
        if (user != null) {
          auth.setCurrentUser(user);
        }
      }

      setState(() => _isVerified = true);
      await Future.delayed(const Duration(milliseconds: 800));
      if (mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil('/home', (route) => false);
      }
    }
  }

  void _resendOTP() {
    if (!_canResend) return;
    final phoneNumber = _extractPhoneNumber();
    if (phoneNumber.isNotEmpty) {
      context.read<AuthService>().sendOTP(phoneNumber);
    }
    _autofillOtpForPhone();
    _timerController.dispose();
    _startResendTimer();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('OTP resent successfully', style: GoogleFonts.inter()),
      backgroundColor: AppTheme.accentEmerald, behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))));
  }

  Widget _buildOtpBoxes() {
    final text = _otpController.text;
    return Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 360), child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _otpFocus.requestFocus(),
      child: Stack(children: [
        Row(
          children: List.generate(6, (i) {
            final filled = i < text.length;
            final active = _otpFocus.hasFocus && i == text.length.clamp(0, 5);
            return Expanded(child: Padding(
              padding: EdgeInsets.only(left: i == 0 ? 0 : 8),
              child: Container(
              height: 54,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A2E),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: active
                      ? AppTheme.lightGold
                      : AppTheme.primaryGold.withValues(alpha: filled ? 0.7 : 0.25),
                  width: active ? 2 : 1.2)),
              child: Text(filled ? text[i] : '',
                style: GoogleFonts.inter(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w600)),
            )));
          }),
        ),
        // Invisible input that receives the keystrokes
        Positioned.fill(
          child: Opacity(
            opacity: 0.0,
            child: TextField(
              controller: _otpController,
              focusNode: _otpFocus,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              showCursor: false,
              enableInteractiveSelection: false,
              decoration: const InputDecoration(
                border: InputBorder.none, filled: false, counterText: '',
                contentPadding: EdgeInsets.zero),
            ),
          ),
        ),
      ]),
    )));
  }

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    String phoneNumber = '+91XXXXXXXXXX';
    if (args is Map) {
      phoneNumber = args['phone'] ?? phoneNumber;
    } else if (args is String) {
      phoneNumber = args;
    }

    return Scaffold(
      body: Container(
        width: double.infinity, height: double.infinity,
        decoration: const BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [Color(0xFF1A1A2E), Color(0xFF16213E)])),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(children: [
              const SizedBox(height: 40),
              // Back button
              Align(alignment: Alignment.centerLeft,
                child: GestureDetector(onTap: () => Navigator.pop(context),
                  child: Container(padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: const Color(0xFF252540), borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.primaryGold.withValues(alpha: 0.2))),
                    child: const Icon(Icons.arrow_back_ios_new, color: AppTheme.primaryGold, size: 18)))),
              const SizedBox(height: 40),
              // Verification Icon
              AnimatedContainer(duration: const Duration(milliseconds: 500), width: 80, height: 80,
                decoration: BoxDecoration(shape: BoxShape.circle,
                  gradient: _isVerified
                      ? const LinearGradient(colors: [Color(0xFF2D6A4F), Color(0xFF40916C)])
                      : AppTheme.goldGradient,
                  boxShadow: [BoxShadow(
                    color: (_isVerified ? AppTheme.accentEmerald : AppTheme.primaryGold).withValues(alpha: 0.3), blurRadius: 20)]),
                child: Icon(_isVerified ? Icons.check : Icons.sms_outlined, size: 36, color: Colors.white)),
              const SizedBox(height: 32),
              Text(_isVerified ? 'Verified!' : 'Verify OTP',
                style: GoogleFonts.playfairDisplay(fontSize: 28, fontWeight: FontWeight.w600, color: Colors.white)),
              const SizedBox(height: 12),
              Text(_isVerified ? 'Welcome to Varso' : 'Enter the 6-digit code sent to\n$phoneNumber',
                textAlign: TextAlign.center, style: GoogleFonts.inter(fontSize: 14, color: Colors.white.withValues(alpha: 0.5), height: 1.5)),
              const SizedBox(height: 40),
              // OTP Input
              if (!_isVerified)
                Container(padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(color: const Color(0xFF252540),
                    borderRadius: BorderRadius.circular(AppTheme.radiusXLarge),
                    border: Border.all(color: AppTheme.primaryGold.withValues(alpha: 0.15))),
                  child: Column(children: [
                    _buildOtpBoxes(),
                    const SizedBox(height: 16),
                    // Error message
                    Consumer<AuthService>(builder: (ctx, auth, _) {
                      if (auth.errorMessage == null) return const SizedBox();
                      return Padding(padding: const EdgeInsets.only(bottom: 12),
                        child: Container(padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: AppTheme.errorRed.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8)),
                          child: Row(children: [
                            const Icon(Icons.error_outline, color: AppTheme.errorRed, size: 16),
                            const SizedBox(width: 8),
                            Expanded(child: Text(auth.errorMessage!, style: GoogleFonts.inter(fontSize: 12, color: AppTheme.errorRed))),
                          ])));
                    }),
                    const SizedBox(height: 12),
                    // Verify Button
                    Consumer<AuthService>(builder: (ctx, auth, _) {
                      return SizedBox(width: double.infinity, height: 50,
                        child: ElevatedButton(
                          onPressed: auth.isLoading ? null : () => _verifyOTP(_otpController.text),
                          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryGold, foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium))),
                          child: auth.isLoading
                              ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : Text('VERIFY', style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 2))));
                    }),
                    const SizedBox(height: 20),
                    // Resend
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text("Didn't receive code? ", style: GoogleFonts.inter(fontSize: 13, color: Colors.white.withValues(alpha: 0.4))),
                      GestureDetector(onTap: _canResend ? _resendOTP : null,
                        child: Text(_canResend ? 'Resend' : 'Resend in ${_resendTimer}s',
                          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600,
                            color: _canResend ? AppTheme.primaryGold : AppTheme.primaryGold.withValues(alpha: 0.4)))),
                    ]),
                  ])),
            ]),
          ),
        ),
      ),
    );
  }
}

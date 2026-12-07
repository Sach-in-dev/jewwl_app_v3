import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class SecurityService {
  static final SecurityService _instance = SecurityService._internal();
  factory SecurityService() => _instance;
  SecurityService._internal();

  /// Enable screenshot and screen recording protection
  Future<void> enableSecureMode() async {
    if (kIsWeb) return; // No protection needed for web (admin panel)

    if (Platform.isAndroid) {
      try {
        // Using method channel to set FLAG_SECURE
        const platform = MethodChannel('com.jewwl.security');
        await platform.invokeMethod('enableSecureFlag');
      } catch (e) {
        debugPrint('Security: Failed to enable secure flag on Android: $e');
      }
    }
    // iOS: Handled via AppDelegate and WidgetsBindingObserver
  }

  /// Disable screenshot protection (for admin if needed)
  Future<void> disableSecureMode() async {
    if (kIsWeb) return;

    if (Platform.isAndroid) {
      try {
        const platform = MethodChannel('com.jewwl.security');
        await platform.invokeMethod('disableSecureFlag');
      } catch (e) {
        debugPrint('Security: Failed to disable secure flag: $e');
      }
    }
  }
}

/// A widget that adds security overlay when app goes to background (iOS)
class SecureAppWrapper extends StatefulWidget {
  final Widget child;

  const SecureAppWrapper({super.key, required this.child});

  @override
  State<SecureAppWrapper> createState() => _SecureAppWrapperState();
}

class _SecureAppWrapperState extends State<SecureAppWrapper>
    with WidgetsBindingObserver {
  bool _isObscured = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (kIsWeb) return;

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      setState(() => _isObscured = true);
    } else if (state == AppLifecycleState.resumed) {
      setState(() => _isObscured = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_isObscured)
          Container(
            color: const Color(0xFFFCF1D8),
            child: const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.lock_outlined, size: 64, color: Color(0xFFA68B57)),
                  SizedBox(height: 16),
                  Text(
                    'Content Protected',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2C2C2C),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_model.dart';
import '../config/constants.dart';

class AuthService extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? _firebaseUser;
  UserModel? _currentUser;
  bool _isLoading = false;
  String? _verificationId;
  int? _resendToken;
  String? _errorMessage;

  User? get firebaseUser => _firebaseUser;
  UserModel? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  bool get isLoggedIn => _firebaseUser != null || _demoLoggedIn;
  bool get isApproved => _currentUser?.isApproved ?? false;
  // Admin status comes ONLY from a server-issued Firebase custom claim
  // (`admin: true`), set via the Admin SDK. It cannot be forged client-side.
  bool get isAdmin => _isAdminClaim || _demoAdmin;
  String? get errorMessage => _errorMessage;

  bool _isAdminClaim = false;

  // DEBUG-ONLY demo login state (never set in release builds).
  bool _demoPending = false;
  bool _demoPendingAdmin = false;
  bool _demoLoggedIn = false;
  bool _demoAdmin = false;
  bool get isAdminLoggedIn => _isAdminClaim;

  static const bool _useAuthTestingMode =
      bool.fromEnvironment('AUTH_TESTING_MODE', defaultValue: false);

  AuthService() {
    // For local testing use Firebase test phone numbers (Console > Auth);
    // never disable app verification in shipped builds.
    if (kDebugMode && _useAuthTestingMode) {
      _auth.setSettings(appVerificationDisabledForTesting: true);
    }
    _auth.authStateChanges().listen(_onAuthStateChanged);
  }

  Future<void> _onAuthStateChanged(User? user) async {
    _firebaseUser = user;
    if (user != null) {
      await _loadAdminClaim(user);
      await _loadUserProfile(user.uid);
    } else {
      _isAdminClaim = false;
      _currentUser = null;
    }
    notifyListeners();
  }

  Future<void> _loadAdminClaim(User user) async {
    try {
      final token = await user.getIdTokenResult(true);
      _isAdminClaim = token.claims?['admin'] == true;
    } catch (e) {
      _isAdminClaim = false;
    }
  }

  Future<void> _loadUserProfile(String uid) async {
    try {
      final doc = await _firestore
          .collection(AppConstants.usersCollection)
          .doc(uid)
          .get();
      if (doc.exists) {
        _currentUser = UserModel.fromFirestore(doc);
      }
    } catch (e) {
      debugPrint('Error loading user profile: $e');
    }
  }

  // Set the current user (called after session validation)
  void setCurrentUser(UserModel user) {
    _currentUser = user;
    notifyListeners();
  }

  // Send OTP to phone number
  Future<void> sendOTP(String phoneNumber) async {
    _isLoading = true;
    _errorMessage = null;

    // Debug-only demo login: skip Firebase SMS entirely.
    if (AppConstants.demoLoginEnabled) {
      _demoPending = true;
      _demoPendingAdmin = phoneNumber.replaceAll(RegExp(r'[\s\-]'), '') ==
          AppConstants.demoAdminPhone;
      _isLoading = false;
      notifyListeners();
      return;
    }
    notifyListeners();

    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        timeout: const Duration(seconds: AppConstants.otpTimeoutSeconds),
        verificationCompleted: (PhoneAuthCredential credential) async {
          await _signInWithCredential(credential);
        },
        verificationFailed: (FirebaseAuthException e) {
          _isLoading = false;
          _errorMessage = '${_getErrorMessage(e.code)} [${e.code}]';
          debugPrint('Firebase Phone Auth Error: ${e.code} - ${e.message}');
          notifyListeners();
        },
        codeSent: (String verificationId, int? resendToken) {
          _verificationId = verificationId;
          _resendToken = resendToken;
          _isLoading = false;
          notifyListeners();
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          _verificationId = verificationId;
        },
        forceResendingToken: _resendToken,
      );
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Failed to send OTP: $e';
      notifyListeners();
    }
  }

  // Verify OTP
  Future<bool> verifyOTP(String otp) async {
    if (AppConstants.demoLoginEnabled && _demoPending) {
      final expected = _demoPendingAdmin
          ? AppConstants.demoAdminOtp
          : AppConstants.demoUserOtp;
      if (otp == expected) {
        _demoLoggedIn = true;
        _demoAdmin = _demoPendingAdmin;
        _errorMessage = null;
        notifyListeners();
        return true;
      }
      _errorMessage = 'Invalid OTP. Please try again.';
      notifyListeners();
      return false;
    }
    if (_verificationId == null) {
      _errorMessage = 'Verification session expired. Please resend OTP.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: otp,
      );
      return await _signInWithCredential(credential);
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Invalid OTP. Please try again.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> _signInWithCredential(PhoneAuthCredential credential) async {
    try {
      final userCredential = await _auth.signInWithCredential(credential);
      final user = userCredential.user;
      if (user != null) {
        _isLoading = false;
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Authentication failed. Please try again.';
      notifyListeners();
      return false;
    }
  }

  // Sign out
  Future<void> signOut() async {
    _demoPending = false;
    _demoLoggedIn = false;
    _demoAdmin = false;
    await _auth.signOut();
    _currentUser = null;
    _verificationId = null;
    _resendToken = null;
    _isAdminClaim = false;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  String _getErrorMessage(String code) {
    switch (code) {
      case 'invalid-phone-number':
        return 'Invalid phone number. Please check and try again.';
      case 'too-many-requests':
        return 'Too many requests. Please try again later.';
      case 'quota-exceeded':
        return 'SMS quota exceeded. Please try again later.';
      case 'billing-not-enabled':
        return 'SMS service not available. Use test phone numbers.';
      default:
        return 'An error occurred. Please try again.';
    }
  }
}

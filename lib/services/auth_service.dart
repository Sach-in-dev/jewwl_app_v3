import 'package:flutter/material.dart';
import '../config/constants.dart';
import '../models/user_model.dart';

/// Local standalone authentication service (no Firebase or external server required).
class AuthService extends ChangeNotifier {
  UserModel? _currentUser;
  bool _isLoading = false;
  String? _errorMessage;

  bool _pendingOtp = false;
  bool _pendingAdmin = false;
  bool _loggedIn = false;
  bool _isAdmin = false;

  UserModel? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  bool get isLoggedIn => _loggedIn;
  bool get isApproved => _currentUser?.isApproved ?? false;
  bool get isAdmin => _isAdmin;
  bool get isAdminLoggedIn => _isAdmin;
  String? get errorMessage => _errorMessage;

  void setCurrentUser(UserModel user) {
    _currentUser = user;
    notifyListeners();
  }

  Future<void> sendOTP(String phoneNumber) async {
    _isLoading = true;
    _errorMessage = null;

    final normalized = phoneNumber.replaceAll(RegExp(r'[\s\-]'), '');
    _pendingOtp = true;
    _pendingAdmin = normalized == AppConstants.demoAdminPhone;
    _isLoading = false;
    notifyListeners();
  }

  Future<bool> verifyOTP(String otp) async {
    if (!_pendingOtp) {
      _errorMessage = 'Verification session expired. Please resend OTP.';
      notifyListeners();
      return false;
    }

    final expected =
        _pendingAdmin ? AppConstants.demoAdminOtp : AppConstants.demoUserOtp;
    if (otp == expected) {
      _loggedIn = true;
      _isAdmin = _pendingAdmin;
      _errorMessage = null;
      notifyListeners();
      return true;
    }

    _errorMessage = 'Invalid OTP. Please try again.';
    notifyListeners();
    return false;
  }

  Future<void> signOut() async {
    _pendingOtp = false;
    _pendingAdmin = false;
    _loggedIn = false;
    _isAdmin = false;
    _currentUser = null;
    _errorMessage = null;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}

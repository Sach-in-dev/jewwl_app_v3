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
  String? _pendingPhone;
  bool _loggedIn = false;
  bool _isAdmin = false;
  String? _loggedInPhone;

  UserModel? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  bool get isLoggedIn => _loggedIn;
  bool get isApproved => _currentUser?.isApproved ?? false;
  bool get isAdmin => _isAdmin;
  bool get isAdminLoggedIn => _isAdmin;
  String? get errorMessage => _errorMessage;

  /// Normalized phone key used to isolate cart storage per signed-in account.
  /// Returns `''` when signed out.
  String get activeCartKey {
    if (!_loggedIn && _currentUser == null) return '';
    if (_isAdmin) return AppConstants.demoAdminPhone;
    final phone = (_currentUser?.phone ?? _loggedInPhone ?? '')
        .replaceAll(RegExp(r'[\s\-]'), '');
    return phone.isNotEmpty ? phone : 'user';
  }

  void setCurrentUser(UserModel user) {
    _currentUser = user;
    notifyListeners();
  }

  Future<void> sendOTP(String phoneNumber) async {
    _isLoading = true;
    _errorMessage = null;

    final normalized = phoneNumber.replaceAll(RegExp(r'[\s\-]'), '');
    _pendingOtp = true;
    _pendingPhone = normalized;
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
      _loggedInPhone = _pendingPhone;
      if (_pendingAdmin ||
          (_currentUser != null &&
              _currentUser!.phone.replaceAll(RegExp(r'[\s\-]'), '') !=
                  _pendingPhone)) {
        _currentUser = null;
      }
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
    _pendingPhone = null;
    _loggedIn = false;
    _isAdmin = false;
    _loggedInPhone = null;
    _currentUser = null;
    _errorMessage = null;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}

import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import 'sync_client.dart';

class SessionService extends ChangeNotifier {
  static const String _usersKey = 'jewwl_registered_users';
  static const String _defaultDurationKey = 'jewwl_default_session_hours';

  final List<UserModel> _registeredUsers = [];
  int _defaultDurationHours = 24;

  List<UserModel> get registeredUsers => List.unmodifiable(_registeredUsers);
  int get defaultDurationHours => _defaultDurationHours;
  int get totalUsers => _registeredUsers.length;
  int get activeUsers => _registeredUsers.where((u) => !u.isSessionExpired && u.isActive).length;
  int get expiredUsers => _registeredUsers.where((u) => u.isSessionExpired).length;

  SessionService() {
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _defaultDurationHours = prefs.getInt(_defaultDurationKey) ?? 24;
      final data = prefs.getString(_usersKey);
      if (data != null) {
        final List<dynamic> list = jsonDecode(data);
        _registeredUsers.clear();
        _registeredUsers.addAll(list.map((e) => UserModel.fromMap(e)));
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading session data: $e');
    }
    unawaited(syncFromServer());
  }

  Future<void> syncFromServer() async {
    final data = await SyncClient.instance.getJson('/api/users');
    if (data == null) return;
    try {
      final remoteUsers = (data['users'] as List? ?? const [])
          .map((e) => UserModel.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
      final remotePhones = remoteUsers.map((u) => _normalize(u.phone)).toSet();

      // Push any locally registered users that don't exist on the server yet.
      final localOnly = _registeredUsers
          .where((u) => !remotePhones.contains(_normalize(u.phone)))
          .toList();
      for (final u in localOnly) {
        await SyncClient.instance.sendJson('POST', '/api/users/register', u.toMap());
      }

      if (data['defaultDurationHours'] is int) {
        _defaultDurationHours = data['defaultDurationHours'] as int;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(_defaultDurationKey, _defaultDurationHours);
      }

      _registeredUsers
        ..clear()
        ..addAll(remoteUsers)
        ..addAll(localOnly);
      await _saveUsers();
      notifyListeners();
    } catch (e) {
      debugPrint('Error syncing users: $e');
    }
  }

  Future<void> _saveUsers() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = jsonEncode(_registeredUsers.map((u) => u.toMap()).toList());
      await prefs.setString(_usersKey, data);
    } catch (e) {
      debugPrint('Error saving users: $e');
    }
  }

  // Clear all registered users (reset)
  Future<void> clearAllUsers() async {
    _registeredUsers.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_usersKey);
    notifyListeners();
  }

  // Clear all data (users + settings)
  Future<void> clearAllData() async {
    _registeredUsers.clear();
    _defaultDurationHours = 24;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_usersKey);
    await prefs.remove(_defaultDurationKey);
    notifyListeners();
  }

  // Register a new user
  Future<void> registerUser({
    required String phone,
    required String firstName,
    required String lastName,
    String? address,
  }) async {
    final normalizedPhone = _normalize(phone);

    // Check if already registered
    final existing = _registeredUsers.indexWhere((u) => _normalize(u.phone) == normalizedPhone);
    if (existing != -1) return; // Already registered

    final user = UserModel(
      uid: 'user_${DateTime.now().millisecondsSinceEpoch}',
      phone: normalizedPhone,
      firstName: firstName,
      lastName: lastName,
      address: address,
      isApproved: true, // Auto-approved for now
      sessionDurationHours: _defaultDurationHours,
      createdAt: DateTime.now(),
    );
    _registeredUsers.add(user);
    await _saveUsers();
    notifyListeners();
    await SyncClient.instance.sendJson('POST', '/api/users/register', user.toMap());
  }

  // Check if phone is registered
  bool isRegistered(String phone) {
    return _registeredUsers.any((u) => _normalize(u.phone) == _normalize(phone));
  }

  // Get user by phone
  UserModel? getUserByPhone(String phone) {
    try {
      return _registeredUsers.firstWhere((u) => _normalize(u.phone) == _normalize(phone));
    } catch (_) {
      return null;
    }
  }

  // Start a session (called on successful login)
  // Only sets sessionStart on FIRST login — re-login preserves the original start time
  Future<void> startSession(String phone) async {
    final index = _registeredUsers.indexWhere((u) => _normalize(u.phone) == _normalize(phone));
    if (index != -1) {
      final user = _registeredUsers[index];
      // Only set sessionStart if it's null (first login) or if session was extended by admin
      if (user.sessionStart == null) {
        _registeredUsers[index] = user.copyWith(
          sessionStart: DateTime.now(),
          lastLogin: DateTime.now(),
          isActive: true,
        );
      } else {
        // Re-login: only update lastLogin, keep original sessionStart
        _registeredUsers[index] = user.copyWith(
          lastLogin: DateTime.now(),
          isActive: true,
        );
      }
      await _saveUsers();
      notifyListeners();
      await SyncClient.instance
          .sendJson('POST', '/api/users/upsert', _registeredUsers[index].toMap());
    }
  }

  // Check if session is valid
  bool isSessionValid(String phone) {
    final user = getUserByPhone(phone);
    if (user == null) return false;
    if (!user.isActive) return false;
    if (user.sessionStart == null) return false;
    return !user.isSessionExpired;
  }

  // Get remaining session time
  Duration? getRemainingTime(String phone) {
    final user = getUserByPhone(phone);
    return user?.remainingSessionTime;
  }

  // Admin: Set per-user session duration
  Future<void> setUserDuration(String phone, int hours) async {
    final index = _registeredUsers.indexWhere((u) => _normalize(u.phone) == _normalize(phone));
    if (index != -1) {
      _registeredUsers[index] = _registeredUsers[index].copyWith(
        sessionDurationHours: hours,
      );
      await _saveUsers();
      notifyListeners();
      await SyncClient.instance
          .sendJson('POST', '/api/users/upsert', _registeredUsers[index].toMap());
    }
  }

  // Admin: Extend session (reset start time + set new duration)
  Future<void> extendSession(String phone, int hours) async {
    final index = _registeredUsers.indexWhere((u) => _normalize(u.phone) == _normalize(phone));
    if (index != -1) {
      _registeredUsers[index] = _registeredUsers[index].copyWith(
        sessionStart: DateTime.now(),
        sessionDurationHours: hours,
        isActive: true,
      );
      await _saveUsers();
      notifyListeners();
      await SyncClient.instance
          .sendJson('POST', '/api/users/upsert', _registeredUsers[index].toMap());
    }
  }

  // Admin: Block a user
  Future<void> blockUser(String phone) async {
    final index = _registeredUsers.indexWhere((u) => _normalize(u.phone) == _normalize(phone));
    if (index != -1) {
      _registeredUsers[index] = _registeredUsers[index].copyWith(isActive: false);
      await _saveUsers();
      notifyListeners();
      await SyncClient.instance
          .sendJson('POST', '/api/users/upsert', _registeredUsers[index].toMap());
    }
  }

  // Admin: Unblock a user
  Future<void> unblockUser(String phone) async {
    final index = _registeredUsers.indexWhere((u) => _normalize(u.phone) == _normalize(phone));
    if (index != -1) {
      _registeredUsers[index] = _registeredUsers[index].copyWith(
        isActive: true,
        sessionStart: DateTime.now(),
      );
      await _saveUsers();
      notifyListeners();
      await SyncClient.instance
          .sendJson('POST', '/api/users/upsert', _registeredUsers[index].toMap());
    }
  }

  // Admin: Set default session duration
  Future<void> setDefaultDuration(int hours) async {
    _defaultDurationHours = hours;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_defaultDurationKey, hours);
    notifyListeners();
    await SyncClient.instance
        .sendJson('PUT', '/api/settings', {'defaultDurationHours': hours});
  }

  String get defaultDurationLabel => _durationLabel(_defaultDurationHours);

  String _durationLabel(int hours) {
    if (hours < 1) return '$hours min';
    if (hours == 1) return '1 Hour';
    if (hours < 24) return '$hours Hours';
    if (hours == 24) return '1 Day';
    if (hours < 168) return '${hours ~/ 24} Days';
    if (hours == 168) return '7 Days';
    if (hours == 720) return '30 Days';
    return '$hours Hours';
  }

  String getUserDurationLabel(String phone) {
    final user = getUserByPhone(phone);
    return user != null ? _durationLabel(user.sessionDurationHours) : 'N/A';
  }

  String getUserStatus(String phone) {
    final user = getUserByPhone(phone);
    if (user == null) return 'Unknown';
    if (!user.isActive) return 'Blocked';
    if (user.sessionStart == null) return 'Never Logged In';
    if (user.isSessionExpired) return 'Expired';
    return 'Active';
  }

  String _normalize(String phone) {
    return phone.replaceAll(RegExp(r'[\s\-]'), '');
  }
}

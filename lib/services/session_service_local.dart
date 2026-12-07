import 'package:flutter/material.dart';
import '../models/user_model.dart';
import 'local_database.dart';

class SessionService extends ChangeNotifier {
  static const String _defaultDurationSettingKey = 'default_session_hours';

  final List<UserModel> _registeredUsers = [];
  int _defaultDurationHours = 24;
  late final Future<void> _ready;

  List<UserModel> get registeredUsers => List.unmodifiable(_registeredUsers);
  int get defaultDurationHours => _defaultDurationHours;
  int get totalUsers => _registeredUsers.length;
  int get activeUsers =>
      _registeredUsers.where((u) => !u.isSessionExpired && u.isActive).length;
  int get expiredUsers =>
      _registeredUsers.where((u) => u.isSessionExpired).length;

  SessionService() {
    _ready = _loadData();
  }

  Future<void> _loadData() async {
    try {
      final durationStr =
          await LocalDatabase.instance.getSetting(_defaultDurationSettingKey);
      _defaultDurationHours = int.tryParse(durationStr ?? '') ?? 24;
      final users = await LocalDatabase.instance.loadUsers();
      _registeredUsers
        ..clear()
        ..addAll(users);
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading session data: $e');
    }
  }

  Future<void> clearAllUsers() async {
    await _ready;
    _registeredUsers.clear();
    await LocalDatabase.instance.clearUsers();
    notifyListeners();
  }

  Future<void> clearAllData() async {
    await _ready;
    _registeredUsers.clear();
    _defaultDurationHours = 24;
    await LocalDatabase.instance.clearUsers();
    await LocalDatabase.instance.removeSetting(_defaultDurationSettingKey);
    notifyListeners();
  }

  Future<void> registerUser({
    required String phone,
    required String firstName,
    required String lastName,
    String? address,
  }) async {
    await _ready;
    final normalizedPhone = _normalize(phone);

    final existing = _registeredUsers
        .indexWhere((u) => _normalize(u.phone) == normalizedPhone);
    if (existing != -1) return;

    final user = UserModel(
      uid: 'user_${DateTime.now().millisecondsSinceEpoch}',
      phone: normalizedPhone,
      firstName: firstName,
      lastName: lastName,
      address: address,
      isApproved: true,
      sessionDurationHours: _defaultDurationHours,
      createdAt: DateTime.now(),
    );
    _registeredUsers.add(user);
    await LocalDatabase.instance.upsertUser(user);
    notifyListeners();
  }

  bool isRegistered(String phone) {
    return _registeredUsers.any((u) => _normalize(u.phone) == _normalize(phone));
  }

  UserModel? getUserByPhone(String phone) {
    try {
      return _registeredUsers
          .firstWhere((u) => _normalize(u.phone) == _normalize(phone));
    } catch (_) {
      return null;
    }
  }

  Future<void> startSession(String phone) async {
    await _ready;
    final index = _registeredUsers
        .indexWhere((u) => _normalize(u.phone) == _normalize(phone));
    if (index != -1) {
      final user = _registeredUsers[index];
      if (user.sessionStart == null) {
        _registeredUsers[index] = user.copyWith(
          sessionStart: DateTime.now(),
          lastLogin: DateTime.now(),
          isActive: true,
        );
      } else {
        _registeredUsers[index] = user.copyWith(
          lastLogin: DateTime.now(),
          isActive: true,
        );
      }
      await LocalDatabase.instance.upsertUser(_registeredUsers[index]);
      notifyListeners();
    }
  }

  bool isSessionValid(String phone) {
    final user = getUserByPhone(phone);
    if (user == null) return false;
    if (!user.isActive) return false;
    if (user.sessionStart == null) return false;
    return !user.isSessionExpired;
  }

  Duration? getRemainingTime(String phone) {
    final user = getUserByPhone(phone);
    return user?.remainingSessionTime;
  }

  Future<void> setUserDuration(String phone, int hours) async {
    await _ready;
    final index = _registeredUsers
        .indexWhere((u) => _normalize(u.phone) == _normalize(phone));
    if (index != -1) {
      _registeredUsers[index] = _registeredUsers[index].copyWith(
        sessionDurationHours: hours,
      );
      await LocalDatabase.instance.upsertUser(_registeredUsers[index]);
      notifyListeners();
    }
  }

  Future<void> extendSession(String phone, int hours) async {
    await _ready;
    final index = _registeredUsers
        .indexWhere((u) => _normalize(u.phone) == _normalize(phone));
    if (index != -1) {
      _registeredUsers[index] = _registeredUsers[index].copyWith(
        sessionStart: DateTime.now(),
        sessionDurationHours: hours,
        isActive: true,
      );
      await LocalDatabase.instance.upsertUser(_registeredUsers[index]);
      notifyListeners();
    }
  }

  Future<void> blockUser(String phone) async {
    await _ready;
    final index = _registeredUsers
        .indexWhere((u) => _normalize(u.phone) == _normalize(phone));
    if (index != -1) {
      _registeredUsers[index] =
          _registeredUsers[index].copyWith(isActive: false);
      await LocalDatabase.instance.upsertUser(_registeredUsers[index]);
      notifyListeners();
    }
  }

  Future<void> unblockUser(String phone) async {
    await _ready;
    final index = _registeredUsers
        .indexWhere((u) => _normalize(u.phone) == _normalize(phone));
    if (index != -1) {
      _registeredUsers[index] = _registeredUsers[index].copyWith(
        isActive: true,
        sessionStart: DateTime.now(),
      );
      await LocalDatabase.instance.upsertUser(_registeredUsers[index]);
      notifyListeners();
    }
  }

  Future<void> setDefaultDuration(int hours) async {
    await _ready;
    _defaultDurationHours = hours;
    await LocalDatabase.instance
        .setSetting(_defaultDurationSettingKey, hours.toString());
    notifyListeners();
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

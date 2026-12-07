import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'sync_client.dart';

class CartActivity {
  final String id;
  final String userPhone;
  final String userName;
  final String productId;
  final String productName;
  final String designCode;
  final String categoryName;
  final String action; // 'added', 'removed', 'updated'
  final int quantity;
  final DateTime timestamp;

  CartActivity({
    required this.id,
    required this.userPhone,
    required this.userName,
    required this.productId,
    required this.productName,
    required this.designCode,
    required this.categoryName,
    required this.action,
    required this.quantity,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'userPhone': userPhone,
    'userName': userName,
    'productId': productId,
    'productName': productName,
    'designCode': designCode,
    'categoryName': categoryName,
    'action': action,
    'quantity': quantity,
    'timestamp': timestamp.toIso8601String(),
  };

  factory CartActivity.fromJson(Map<String, dynamic> json) => CartActivity(
    id: json['id'] ?? '',
    userPhone: json['userPhone'] ?? '',
    userName: json['userName'] ?? '',
    productId: json['productId'] ?? '',
    productName: json['productName'] ?? '',
    designCode: json['designCode'] ?? '',
    categoryName: json['categoryName'] ?? '',
    action: json['action'] ?? '',
    quantity: json['quantity'] ?? 0,
    timestamp: DateTime.tryParse(json['timestamp'] ?? '') ?? DateTime.now(),
  );
}

class CartActivityService extends ChangeNotifier {
  static const String _storageKey = 'jewwl_cart_activity';
  final List<CartActivity> _activities = [];

  List<CartActivity> get activities => List.unmodifiable(_activities);
  int get totalCount => _activities.length;
  int get todayCount => _activities.where((a) {
    final now = DateTime.now();
    return a.timestamp.day == now.day && a.timestamp.month == now.month && a.timestamp.year == now.year;
  }).length;

  CartActivityService() {
    _loadActivities();
  }

  Future<void> _loadActivities() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = prefs.getString(_storageKey);
      if (data != null) {
        final List<dynamic> list = jsonDecode(data);
        _activities.clear();
        _activities.addAll(list.map((e) => CartActivity.fromJson(e)));
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error loading cart activities: $e');
    }
    unawaited(syncFromServer());
  }

  Future<void> syncFromServer() async {
    final data = await SyncClient.instance.getJson('/api/cart-activity');
    if (data == null) return;
    try {
      final remote = (data['activities'] as List? ?? const [])
          .map((e) => CartActivity.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final remoteIds = remote.map((a) => a.id).toSet();
      final localOnly = _activities.where((a) => !remoteIds.contains(a.id)).toList();
      for (final a in localOnly.reversed) {
        await SyncClient.instance.sendJson('POST', '/api/cart-activity', a.toJson());
      }
      _activities
        ..clear()
        ..addAll(localOnly)
        ..addAll(remote);
      await _saveActivities();
      notifyListeners();
    } catch (e) {
      debugPrint('Error syncing cart activities: $e');
    }
  }

  Future<void> _saveActivities() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Keep only last 500 activities
      if (_activities.length > 500) {
        _activities.removeRange(500, _activities.length);
      }
      final data = jsonEncode(_activities.map((a) => a.toJson()).toList());
      await prefs.setString(_storageKey, data);
    } catch (e) {
      debugPrint('Error saving cart activities: $e');
    }
  }

  Future<void> logActivity({
    required String userPhone,
    required String userName,
    required String productId,
    required String productName,
    required String designCode,
    required String categoryName,
    required String action,
    required int quantity,
  }) async {
    final activity = CartActivity(
      id: 'CA-${DateTime.now().millisecondsSinceEpoch}',
      userPhone: userPhone,
      userName: userName,
      productId: productId,
      productName: productName,
      designCode: designCode,
      categoryName: categoryName,
      action: action,
      quantity: quantity,
      timestamp: DateTime.now(),
    );
    _activities.insert(0, activity);
    await _saveActivities();
    notifyListeners();
    await SyncClient.instance.sendJson('POST', '/api/cart-activity', activity.toJson());
  }

  List<CartActivity> getByPhone(String phone) {
    return _activities.where((a) => a.userPhone == phone).toList();
  }

  String timeAgo(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inSeconds < 60) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${date.day}/${date.month}/${date.year}';
  }
}

import 'package:flutter/material.dart';
import 'local_database.dart';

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
        timestamp:
            DateTime.tryParse(json['timestamp'] ?? '') ?? DateTime.now(),
      );
}

class CartActivityService extends ChangeNotifier {
  final List<CartActivity> _activities = [];
  late final Future<void> _ready;

  List<CartActivity> get activities => List.unmodifiable(_activities);
  int get totalCount => _activities.length;
  int get todayCount => _activities.where((a) {
        final now = DateTime.now();
        return a.timestamp.day == now.day &&
            a.timestamp.month == now.month &&
            a.timestamp.year == now.year;
      }).length;

  CartActivityService() {
    _ready = _loadActivities();
  }

  Future<void> _loadActivities() async {
    try {
      final rows = await LocalDatabase.instance.loadCartActivities();
      _activities
        ..clear()
        ..addAll(rows.map(CartActivity.fromJson));
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading cart activities: $e');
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
    await _ready;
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
    if (_activities.length > 500) {
      _activities.removeRange(500, _activities.length);
    }
    await LocalDatabase.instance.insertCartActivity(activity.toJson());
    notifyListeners();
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

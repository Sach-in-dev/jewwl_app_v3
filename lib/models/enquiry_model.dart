import 'cart_item_model.dart';

enum EnquiryStatus { pending, inProgress, completed, rejected }

class EnquiryModel {
  final String id;
  final String userId;
  final String userName;
  final String userPhone;
  final String businessName;
  final List<CartItemModel> items;
  final String? notes;
  final String? deliveryTimeline;
  final EnquiryStatus status;
  final String? adminNotes;
  final DateTime createdAt;
  final DateTime? updatedAt;

  EnquiryModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userPhone,
    this.businessName = '',
    required this.items,
    this.notes,
    this.deliveryTimeline,
    this.status = EnquiryStatus.pending,
    this.adminNotes,
    DateTime? createdAt,
    this.updatedAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory EnquiryModel.fromMap(Map<String, dynamic> data) {
    return EnquiryModel(
      id: data['id'] ?? '',
      userId: data['userId'] ?? '',
      userName: data['userName'] ?? '',
      userPhone: data['userPhone'] ?? '',
      businessName: data['businessName'] ?? '',
      items: (data['items'] as List<dynamic>? ?? const [])
          .map((item) => CartItemModel.fromMap(Map<String, dynamic>.from(item as Map)))
          .toList(),
      notes: data['notes'],
      deliveryTimeline: data['deliveryTimeline'],
      status: EnquiryStatus.values.firstWhere(
        (e) => e.name == (data['status'] ?? 'pending'),
        orElse: () => EnquiryStatus.pending,
      ),
      adminNotes: data['adminNotes'],
      createdAt: data['createdAt'] != null
          ? DateTime.tryParse(data['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: data['updatedAt'] != null
          ? DateTime.tryParse(data['updatedAt'].toString())
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'userName': userName,
      'userPhone': userPhone,
      'businessName': businessName,
      'items': items.map((item) => item.toMap()).toList(),
      'notes': notes,
      'deliveryTimeline': deliveryTimeline,
      'status': status.name,
      'adminNotes': adminNotes,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  int get totalItems => items.fold(0, (sum, item) => sum + item.quantity);

  String get statusLabel {
    switch (status) {
      case EnquiryStatus.pending:
        return 'Pending';
      case EnquiryStatus.inProgress:
        return 'In Progress';
      case EnquiryStatus.completed:
        return 'Completed';
      case EnquiryStatus.rejected:
        return 'Rejected';
    }
  }
}

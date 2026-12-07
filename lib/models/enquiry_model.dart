import 'package:cloud_firestore/cloud_firestore.dart';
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

  factory EnquiryModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return EnquiryModel(
      id: doc.id,
      userId: data['userId'] ?? '',
      userName: data['userName'] ?? '',
      userPhone: data['userPhone'] ?? '',
      businessName: data['businessName'] ?? '',
      items: (data['items'] as List<dynamic>?)
              ?.map((item) =>
                  CartItemModel.fromMap(item as Map<String, dynamic>))
              .toList() ??
          [],
      notes: data['notes'],
      deliveryTimeline: data['deliveryTimeline'],
      status: EnquiryStatus.values.firstWhere(
        (e) => e.name == (data['status'] ?? 'pending'),
        orElse: () => EnquiryStatus.pending,
      ),
      adminNotes: data['adminNotes'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'userName': userName,
      'userPhone': userPhone,
      'businessName': businessName,
      'items': items.map((item) => item.toMap()).toList(),
      'notes': notes,
      'deliveryTimeline': deliveryTimeline,
      'status': status.name,
      'adminNotes': adminNotes,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': updatedAt != null
          ? Timestamp.fromDate(updatedAt!)
          : FieldValue.serverTimestamp(),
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

import 'package:flutter/material.dart';
import 'local_database.dart';

class EnquiryModel {
  final String id;
  final String userName;
  final String userPhone;
  final String businessName;
  final String timeline;
  final String notes;
  final List<Map<String, dynamic>> items;
  final DateTime createdAt;
  String status; // Pending, In Progress, Completed, Rejected

  EnquiryModel({
    required this.id,
    required this.userName,
    required this.userPhone,
    required this.businessName,
    required this.timeline,
    required this.notes,
    required this.items,
    required this.createdAt,
    this.status = 'Pending',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'userName': userName,
        'userPhone': userPhone,
        'businessName': businessName,
        'timeline': timeline,
        'notes': notes,
        'items': items,
        'createdAt': createdAt.toIso8601String(),
        'status': status,
      };

  factory EnquiryModel.fromJson(Map<String, dynamic> json) => EnquiryModel(
        id: json['id'] ?? '',
        userName: json['userName'] ?? '',
        userPhone: json['userPhone'] ?? '',
        businessName: json['businessName'] ?? '',
        timeline: json['timeline'] ?? '',
        notes: json['notes'] ?? '',
        items: (json['items'] as List? ?? const [])
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList(),
        createdAt:
            DateTime.tryParse(json['createdAt'] ?? '') ?? DateTime.now(),
        status: json['status'] ?? 'Pending',
      );
}

class EnquiryService extends ChangeNotifier {
  final List<EnquiryModel> _enquiries = [];
  late final Future<void> _ready;

  List<EnquiryModel> get enquiries => List.unmodifiable(_enquiries);
  int get pendingCount =>
      _enquiries.where((e) => e.status == 'Pending').length;
  int get totalCount => _enquiries.length;

  EnquiryService() {
    _ready = _loadEnquiries();
  }

  Future<void> _loadEnquiries() async {
    try {
      final rows = await LocalDatabase.instance.loadEnquiries();
      _enquiries
        ..clear()
        ..addAll(rows.map(EnquiryModel.fromJson));
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading enquiries: $e');
    }
  }

  Future<String> submitEnquiry({
    required String userName,
    required String userPhone,
    required String businessName,
    required String timeline,
    required String notes,
    required List<Map<String, dynamic>> items,
  }) async {
    await _ready;
    final id =
        'ENQ-${DateTime.now().millisecondsSinceEpoch.toString().substring(5)}';
    final enquiry = EnquiryModel(
      id: id,
      userName: userName,
      userPhone: userPhone,
      businessName: businessName,
      timeline: timeline,
      notes: notes,
      items: items,
      createdAt: DateTime.now(),
    );
    _enquiries.insert(0, enquiry);
    await LocalDatabase.instance.insertEnquiry(enquiry.toJson());
    notifyListeners();
    return id;
  }

  Future<void> updateStatus(String enquiryId, String newStatus) async {
    await _ready;
    final index = _enquiries.indexWhere((e) => e.id == enquiryId);
    if (index != -1) {
      _enquiries[index].status = newStatus;
      await LocalDatabase.instance.updateEnquiryStatus(enquiryId, newStatus);
      notifyListeners();
    }
  }

  List<EnquiryModel> getByPhone(String phone) {
    return _enquiries.where((e) => e.userPhone == phone).toList();
  }
}

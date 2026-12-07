import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    items: List<Map<String, dynamic>>.from(json['items'] ?? []),
    createdAt: DateTime.tryParse(json['createdAt'] ?? '') ?? DateTime.now(),
    status: json['status'] ?? 'Pending',
  );
}

class EnquiryService extends ChangeNotifier {
  static const String _storageKey = 'jewwl_enquiries';
  final List<EnquiryModel> _enquiries = [];

  List<EnquiryModel> get enquiries => List.unmodifiable(_enquiries);
  int get pendingCount => _enquiries.where((e) => e.status == 'Pending').length;
  int get totalCount => _enquiries.length;

  EnquiryService() {
    _loadEnquiries();
  }

  Future<void> _loadEnquiries() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = prefs.getString(_storageKey);
      if (data != null) {
        final List<dynamic> list = jsonDecode(data);
        _enquiries.clear();
        _enquiries.addAll(list.map((e) => EnquiryModel.fromJson(e)));
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error loading enquiries: $e');
    }
  }

  Future<void> _saveEnquiries() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = jsonEncode(_enquiries.map((e) => e.toJson()).toList());
      await prefs.setString(_storageKey, data);
    } catch (e) {
      debugPrint('Error saving enquiries: $e');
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
    final id = 'ENQ-${DateTime.now().millisecondsSinceEpoch.toString().substring(5)}';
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
    await _saveEnquiries();
    notifyListeners();
    return id;
  }

  Future<void> updateStatus(String enquiryId, String newStatus) async {
    final index = _enquiries.indexWhere((e) => e.id == enquiryId);
    if (index != -1) {
      _enquiries[index].status = newStatus;
      await _saveEnquiries();
      notifyListeners();
    }
  }

  List<EnquiryModel> getByPhone(String phone) {
    return _enquiries.where((e) => e.userPhone == phone).toList();
  }
}

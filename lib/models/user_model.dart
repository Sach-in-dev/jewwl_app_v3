import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String phone;
  final String firstName;
  final String lastName;
  final String? address;
  final String? businessName;
  final String? email;
  final String? gstNumber;
  final String? city;
  final String? state;
  final bool isApproved;
  final bool isAdmin;
  final bool isActive;
  final int sessionDurationHours; // Per-user session duration (admin-configurable)
  final DateTime createdAt;
  final DateTime? lastLogin;
  final DateTime? sessionStart;

  UserModel({
    required this.uid,
    required this.phone,
    this.firstName = '',
    this.lastName = '',
    this.address,
    this.businessName,
    this.email,
    this.gstNumber,
    this.city,
    this.state,
    this.isApproved = false,
    this.isAdmin = false,
    this.isActive = true,
    this.sessionDurationHours = 24,
    DateTime? createdAt,
    this.lastLogin,
    this.sessionStart,
  }) : createdAt = createdAt ?? DateTime.now();

  String get name => '$firstName $lastName'.trim();

  String get displayName => name.isNotEmpty ? name : phone;

  bool get isSessionExpired {
    if (sessionStart == null) return false;
    final expiry = sessionStart!.add(Duration(hours: sessionDurationHours));
    return DateTime.now().isAfter(expiry);
  }

  DateTime? get sessionExpiry {
    if (sessionStart == null) return null;
    return sessionStart!.add(Duration(hours: sessionDurationHours));
  }

  Duration? get remainingSessionTime {
    if (sessionExpiry == null) return null;
    final remaining = sessionExpiry!.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return UserModel(
      uid: doc.id,
      phone: data['phone'] ?? '',
      firstName: data['firstName'] ?? data['name'] ?? '',
      lastName: data['lastName'] ?? '',
      address: data['address'],
      businessName: data['businessName'],
      email: data['email'],
      gstNumber: data['gstNumber'],
      city: data['city'],
      state: data['state'],
      isApproved: data['isApproved'] ?? false,
      isAdmin: data['isAdmin'] ?? false,
      isActive: data['isActive'] ?? true,
      sessionDurationHours: data['sessionDurationHours'] ?? 24,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      lastLogin: (data['lastLogin'] as Timestamp?)?.toDate(),
      sessionStart: (data['sessionStart'] as Timestamp?)?.toDate(),
    );
  }

  factory UserModel.fromMap(Map<String, dynamic> data) {
    return UserModel(
      uid: data['uid'] ?? '',
      phone: data['phone'] ?? '',
      firstName: data['firstName'] ?? '',
      lastName: data['lastName'] ?? '',
      address: data['address'],
      businessName: data['businessName'],
      email: data['email'],
      gstNumber: data['gstNumber'],
      city: data['city'],
      state: data['state'],
      isApproved: data['isApproved'] ?? false,
      isAdmin: data['isAdmin'] ?? false,
      isActive: data['isActive'] ?? true,
      sessionDurationHours: data['sessionDurationHours'] ?? 24,
      createdAt: data['createdAt'] != null ? DateTime.tryParse(data['createdAt']) ?? DateTime.now() : DateTime.now(),
      lastLogin: data['lastLogin'] != null ? DateTime.tryParse(data['lastLogin']) : null,
      sessionStart: data['sessionStart'] != null ? DateTime.tryParse(data['sessionStart']) : null,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'phone': phone,
      'firstName': firstName,
      'lastName': lastName,
      'address': address,
      'businessName': businessName,
      'email': email,
      'gstNumber': gstNumber,
      'city': city,
      'state': state,
      'isApproved': isApproved,
      'isAdmin': isAdmin,
      'isActive': isActive,
      'sessionDurationHours': sessionDurationHours,
      'createdAt': Timestamp.fromDate(createdAt),
      'lastLogin': lastLogin != null ? Timestamp.fromDate(lastLogin!) : null,
      'sessionStart': sessionStart != null ? Timestamp.fromDate(sessionStart!) : null,
    };
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'phone': phone,
      'firstName': firstName,
      'lastName': lastName,
      'address': address,
      'businessName': businessName,
      'email': email,
      'gstNumber': gstNumber,
      'city': city,
      'state': state,
      'isApproved': isApproved,
      'isAdmin': isAdmin,
      'isActive': isActive,
      'sessionDurationHours': sessionDurationHours,
      'createdAt': createdAt.toIso8601String(),
      'lastLogin': lastLogin?.toIso8601String(),
      'sessionStart': sessionStart?.toIso8601String(),
    };
  }

  UserModel copyWith({
    String? uid,
    String? phone,
    String? firstName,
    String? lastName,
    String? address,
    String? businessName,
    String? email,
    String? gstNumber,
    String? city,
    String? state,
    bool? isApproved,
    bool? isAdmin,
    bool? isActive,
    int? sessionDurationHours,
    DateTime? createdAt,
    DateTime? lastLogin,
    DateTime? sessionStart,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      phone: phone ?? this.phone,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      address: address ?? this.address,
      businessName: businessName ?? this.businessName,
      email: email ?? this.email,
      gstNumber: gstNumber ?? this.gstNumber,
      city: city ?? this.city,
      state: state ?? this.state,
      isApproved: isApproved ?? this.isApproved,
      isAdmin: isAdmin ?? this.isAdmin,
      isActive: isActive ?? this.isActive,
      sessionDurationHours: sessionDurationHours ?? this.sessionDurationHours,
      createdAt: createdAt ?? this.createdAt,
      lastLogin: lastLogin ?? this.lastLogin,
      sessionStart: sessionStart ?? this.sessionStart,
    );
  }
}

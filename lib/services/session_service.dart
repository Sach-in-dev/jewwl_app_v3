import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/constants.dart';

class SessionService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Get admin-configured session duration in hours
  Future<int> getSessionDurationHours() async {
    try {
      final doc = await _firestore
          .collection(AppConstants.settingsCollection)
          .doc(AppConstants.appConfigDoc)
          .get();

      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        return data['sessionDurationHours'] ??
            AppConstants.defaultSessionDurationHours;
      }
    } catch (e) {
      debugPrint('Error fetching session duration: $e');
    }
    return AppConstants.defaultSessionDurationHours;
  }

  // Check if the current session is still valid
  Future<bool> isSessionValid(DateTime? sessionStart) async {
    if (sessionStart == null) return false;

    final durationHours = await getSessionDurationHours();
    final expiryTime = sessionStart.add(Duration(hours: durationHours));
    return DateTime.now().isBefore(expiryTime);
  }

  // Update session duration (Admin only)
  Future<void> updateSessionDuration(int hours) async {
    await _firestore
        .collection(AppConstants.settingsCollection)
        .doc(AppConstants.appConfigDoc)
        .set(
      {'sessionDurationHours': hours},
      SetOptions(merge: true),
    );
  }

  // Store session start time locally
  Future<void> saveSessionStartLocally() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'session_start', DateTime.now().toIso8601String());
  }

  // Get locally stored session start time
  Future<DateTime?> getLocalSessionStart() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString('session_start');
    if (stored != null) {
      return DateTime.parse(stored);
    }
    return null;
  }

  // Clear session data
  Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('session_start');
  }
}

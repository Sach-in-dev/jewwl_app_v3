import 'package:flutter/foundation.dart' show kDebugMode;

class AppConstants {
  // App Info
  static const String appName = 'Varso';
  static const String appTagline = 'The Heritage Jewellery';
  static const String appVersion = '1.0.0';

  // Firebase Collections
  static const String usersCollection = 'users';
  static const String categoriesCollection = 'categories';
  static const String subcategoriesCollection = 'subcategories';
  static const String productsCollection = 'products';
  static const String enquiriesCollection = 'enquiries';
  static const String settingsCollection = 'settings';
  static const String appConfigDoc = 'app_config';

  // Storage Paths
  static const String productImagesPath = 'product_images';
  static const String categoryImagesPath = 'category_images';
  static const String bannerImagesPath = 'banner_images';

  // Session Defaults
  static const int defaultSessionDurationHours = 24;
  static const List<Map<String, dynamic>> sessionDurationOptions = [
    {'label': '1 Hour', 'hours': 1},
    {'label': '6 Hours', 'hours': 6},
    {'label': '24 Hours', 'hours': 24},
    {'label': '7 Days', 'hours': 168},
    {'label': '30 Days', 'hours': 720},
  ];

  // Pagination
  static const int productsPerPage = 20;
  static const int usersPerPage = 50;

  // OTP
  static const int otpLength = 6;
  static const int otpTimeoutSeconds = 60;

  // DEBUG-ONLY demo login (skips Firebase SMS). Ignored in release builds.
  static const String demoAdminPhone = '+917213456578';
  static const String demoAdminOtp = '999999';
  static const String demoUserOtp = '123456';
  // Demo login is on in debug builds, or in any build compiled with
  // --dart-define=DEMO_LOGIN=true. A normal release build has it OFF.
  static const bool demoLoginEnabled =
      kDebugMode || bool.fromEnvironment('DEMO_LOGIN', defaultValue: false);

  // Image
  static const int maxImageWidth = 1200;
  static const int maxImageHeight = 1200;
  static const int imageQuality = 85;
  static const int maxImagesPerProduct = 10;
}

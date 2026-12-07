class AppConstants {
  // App Info
  static const String appName = 'Varso';
  static const String appTagline = 'The Heritage Jewellery';
  static const String appVersion = '1.0.0';

  // Local SQLite defaults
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

  // OTP (Local Standalone Auth)
  static const int otpLength = 6;
  static const int otpTimeoutSeconds = 60;
  static const String demoAdminPhone = '+917213456578';
  static const String demoAdminOtp = '999999';
  static const String demoUserOtp = '123456';

  // Standalone local OTP is always enabled when Firebase Auth is not used.
  static const bool demoLoginEnabled = true;

  // Image
  static const int maxImageWidth = 1200;
  static const int maxImageHeight = 1200;
  static const int imageQuality = 85;
  static const int maxImagesPerProduct = 10;
}

import 'package:flutter/material.dart';
import '../screens/splash/splash_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/signup_screen.dart';
import '../screens/auth/otp_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/catalog/products_screen.dart';
import '../screens/catalog/product_detail_screen.dart';
import '../screens/catalog/search_screen.dart';
import '../screens/cart/enquiry_screen.dart';
import '../screens/enquiries/my_enquiries_screen.dart';
import '../screens/admin/admin_dashboard.dart';
import '../screens/admin/bulk_product_form_screen.dart';
import '../screens/admin/import_products_screen.dart';
import '../screens/admin/manage_products_screen.dart';
import '../screens/admin/product_form_screen.dart';

class AppRoutes {
  static const String splash = '/';
  static const String login = '/login';
  static const String signup = '/signup';
  static const String otp = '/otp';
  static const String home = '/home';
  static const String products = '/products';
  static const String productDetail = '/product-detail';
  static const String search = '/search';
  static const String enquiry = '/enquiry';
  static const String myEnquiries = '/my-enquiries';
  static const String admin = '/admin';
  static const String addProduct = '/add-product';
  static const String bulkAddProducts = '/bulk-add-products';
  static const String manageProducts = '/manage-products';
  static const String importProducts = '/import-products';

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    Widget page;
    switch (settings.name) {
      case splash:
        page = const SplashScreen();
        break;
      case login:
        page = const LoginScreen();
        break;
      case signup:
        page = const SignupScreen();
        break;
      case otp:
        page = const OtpScreen();
        break;
      case home:
        final args = settings.arguments;
        int initialTab = 0;
        if (args is Map && args['tab'] != null) {
          initialTab = args['tab'] as int;
        }
        page = HomeScreen(initialTab: initialTab);
        break;
      case products:
        page = const ProductsScreen();
        break;
      case productDetail:
        page = const ProductDetailScreen();
        break;
      case search:
        page = const SearchScreen();
        break;
      case enquiry:
        page = const EnquiryScreen();
        break;
      case myEnquiries:
        page = const MyEnquiriesScreen();
        break;
      case addProduct:
        page = const ProductFormScreen();
        break;
      case bulkAddProducts:
        page = const BulkProductFormScreen();
        break;
      case manageProducts:
        page = const ManageProductsScreen();
        break;
      case importProducts:
        page = const ImportProductsScreen();
        break;
      case admin:
        page = const AdminDashboard();
        break;
      default:
        page = const SplashScreen();
    }
    return MaterialPageRoute(builder: (_) => page, settings: settings);
  }
}

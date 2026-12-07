import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:jewwl_app/config/constants.dart';
import 'package:jewwl_app/models/product_model.dart';
import 'package:jewwl_app/providers/cart_provider.dart';
import 'package:jewwl_app/providers/catalog_provider.dart';
import 'package:jewwl_app/screens/admin/bulk_product_form_screen.dart';
import 'package:jewwl_app/screens/home/home_screen.dart';
import 'package:jewwl_app/services/auth_service.dart';
import 'package:jewwl_app/services/cart_activity_service.dart';
import 'package:jewwl_app/services/catalog_store.dart';
import 'package:jewwl_app/services/enquiry_service.dart';
import 'package:jewwl_app/services/local_database.dart';
import 'package:jewwl_app/services/local_image_storage.dart';
import 'package:jewwl_app/services/session_service_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LocalDatabase.instance.resetForTest();
    CatalogStore.instance.resetForTest();
  });

  test('AuthService standalone OTP login works for admin and users', () async {
    final auth = AuthService();

    await auth.sendOTP(AppConstants.demoAdminPhone);
    expect(await auth.verifyOTP('000000'), isFalse);
    expect(await auth.verifyOTP(AppConstants.demoAdminOtp), isTrue);
    expect(auth.isLoggedIn, isTrue);
    expect(auth.isAdmin, isTrue);

    await auth.signOut();
    expect(auth.isLoggedIn, isFalse);

    await auth.sendOTP('+919876543210');
    expect(await auth.verifyOTP(AppConstants.demoUserOtp), isTrue);
    expect(auth.isLoggedIn, isTrue);
    expect(auth.isAdmin, isFalse);
  });

  test('CatalogStore, SessionService, and EnquiryService persist locally without Firebase', () async {
    await CatalogStore.instance.load();
    final cat = await CatalogStore.instance.addCategory('Anklets');
    expect(cat, isNotNull);

    final ok = await CatalogStore.instance.saveProduct(ProductModel(
      id: 'local_ank_1',
      name: 'Silver Payal',
      designCode: 'PYL-001',
      categoryId: cat!.id,
      categoryName: cat.name,
      imageUrls: const [],
    ));
    expect(ok, isTrue);
    expect(CatalogStore.instance.byId('local_ank_1')?.name, 'Silver Payal');

    final session = SessionService();
    await session.registerUser(
      phone: '+919876543210',
      firstName: 'Meera',
      lastName: 'Jewels',
    );
    expect(session.isRegistered('+919876543210'), isTrue);
    await session.startSession('+919876543210');
    expect(session.isSessionValid('+919876543210'), isTrue);

    final enquiries = EnquiryService();
    final id = await enquiries.submitEnquiry(
      userName: 'Meera',
      userPhone: '+919876543210',
      businessName: 'Meera Jewels',
      timeline: 'Standard (7-14 days)',
      notes: 'Test order',
      items: const [
        {'productName': 'Silver Payal', 'quantity': 2},
      ],
    );
    expect(id, startsWith('ENQ-'));
    expect(enquiries.getByPhone('+919876543210').length, 1);
  });

  test('LocalImageStorage shrinks oversized images to JPEG bytes', () {
    final big = img.Image(width: 1600, height: 1200);
    img.fill(big, color: img.ColorRgb8(180, 140, 80));
    final raw = Uint8List.fromList(img.encodePng(big));

    final shrunk = LocalImageStorage.shrinkToJpeg(raw);
    expect(shrunk, isNotNull);
    final decoded = img.decodeJpg(shrunk!);
    expect(decoded, isNotNull);
    expect(decoded!.width, 900);
    expect(decoded.height, 675);
  });

  testWidgets('BulkProductFormScreen shows simple photo & category workflow for admin', (tester) async {
    final auth = AuthService();
    await auth.sendOTP(AppConstants.demoAdminPhone);
    await auth.verifyOTP(AppConstants.demoAdminOtp);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: auth,
        child: const MaterialApp(
          home: BulkProductFormScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bulk Add Products'), findsOneWidget);
    expect(find.text('Choose photos'), findsOneWidget);
    expect(find.text('Take photo'), findsOneWidget);
    expect(find.text('Necklaces'), findsOneWidget);
    expect(find.text('New'), findsOneWidget);
  });

  testWidgets('HomeScreen back button returns from Cart tab to Home tab instead of exiting', (tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthService()),
          ChangeNotifierProvider(create: (_) => CatalogProvider()),
          ChangeNotifierProvider(create: (_) => CartProvider()),
          ChangeNotifierProvider(create: (_) => EnquiryService()),
          ChangeNotifierProvider(create: (_) => SessionService()),
          ChangeNotifierProvider(create: (_) => CartActivityService()),
        ],
        child: const MaterialApp(
          home: HomeScreen(initialTab: 2),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Currently on Cart tab (2)
    expect(find.text('Your Enquiry Cart is Empty'), findsOneWidget);

    // System back should move to Home tab (0), not pop out of the app
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Collections'), findsOneWidget);

    // System back on Home tab should show "Press back again to exit"
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Press back again to exit'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:jewwl_app/config/constants.dart';
import 'package:jewwl_app/models/product_model.dart';
import 'package:jewwl_app/providers/cart_provider.dart';
import 'package:jewwl_app/screens/auth/otp_screen.dart';
import 'package:jewwl_app/services/auth_service.dart';
import 'package:jewwl_app/services/cart_activity_service.dart';
import 'package:jewwl_app/services/local_database.dart';
import 'package:jewwl_app/services/session_service_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('Cart isolation per user and admin', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('carts stay strictly separated between User A, User B, and Admin', () async {
      final auth = AuthService();
      final activity = CartActivityService();
      final cart = CartProvider();
      cart.setServices(activity, auth);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final prodA = ProductModel(
        id: 'p_a',
        name: 'Gold Ring A',
        designCode: 'R001',
        categoryId: 'cat_rings',
        categoryName: 'Rings',
      );
      final prodB = ProductModel(
        id: 'p_b',
        name: 'Gold Bangle B',
        designCode: 'B002',
        categoryId: 'cat_bangles',
        categoryName: 'Bangles',
      );
      final prodAdmin = ProductModel(
        id: 'p_adm',
        name: 'Admin Necklace',
        designCode: 'N003',
        categoryId: 'cat_necklaces',
        categoryName: 'Necklaces',
      );

      // 1. User A logs in and adds Ring A
      await auth.sendOTP('+919999900001');
      expect(await auth.verifyOTP(AppConstants.demoUserOtp), isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(cart.isEmpty, isTrue);

      cart.addToCart(prodA);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(cart.itemCount, 1);
      expect(cart.items.first.designCode, 'R001');

      // 2. Logout clears visible cart immediately
      await auth.signOut();
      expect(cart.isEmpty, isTrue);

      // 3. User B logs in -> does not see User A's cart
      await auth.sendOTP('+919999900002');
      expect(await auth.verifyOTP(AppConstants.demoUserOtp), isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(cart.isEmpty, isTrue);

      cart.addToCart(prodB);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(cart.itemCount, 1);
      expect(cart.items.first.designCode, 'B002');

      // 4. User B logs out, Admin logs in -> Admin cart is empty/separate
      await auth.signOut();
      expect(cart.isEmpty, isTrue);

      await auth.sendOTP(AppConstants.demoAdminPhone);
      expect(await auth.verifyOTP(AppConstants.demoAdminOtp), isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(cart.isEmpty, isTrue);

      cart.addToCart(prodAdmin);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(cart.itemCount, 1);
      expect(cart.items.first.designCode, 'N003');

      // 5. Admin logs out, User A logs back in -> User A's cart returns intact
      await auth.signOut();
      expect(cart.isEmpty, isTrue);

      await auth.sendOTP('+919999900001');
      expect(await auth.verifyOTP(AppConstants.demoUserOtp), isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(cart.itemCount, 1);
      expect(cart.items.first.designCode, 'R001');

      // 6. Verify persisted storage per owner key
      final userBStored =
          await LocalDatabase.instance.loadCartItems(userPhone: '+919999900002');
      final adminStored = await LocalDatabase.instance
          .loadCartItems(userPhone: AppConstants.demoAdminPhone);
      expect(userBStored.map((e) => e.designCode).toList(), ['B002']);
      expect(adminStored.map((e) => e.designCode).toList(), ['N003']);

      cart.dispose();
    });
  });

  group('OtpScreen auto-fill and VERIFY-only login', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    Widget buildOtpHarness({
      required AuthService auth,
      required SessionService session,
      required String phoneNumber,
    }) {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: session),
        ],
        child: MaterialApp(
          onGenerateRoute: (settings) {
            if (settings.name == '/home') {
              return MaterialPageRoute(
                builder: (_) => const Scaffold(body: Text('HOME_SCREEN')),
              );
            }
            return MaterialPageRoute(
              settings: RouteSettings(
                name: '/otp',
                arguments: {'phone': phoneNumber, 'mode': 'login'},
              ),
              builder: (_) => const OtpScreen(),
            );
          },
        ),
      );
    }

    testWidgets('admin OTP auto-fills 999999 and logs in only when VERIFY is tapped',
        (tester) async {
      final auth = AuthService();
      late SessionService session;
      await tester.runAsync(() async {
        session = SessionService();
      });
      await auth.sendOTP(AppConstants.demoAdminPhone);

      await tester.pumpWidget(buildOtpHarness(
        auth: auth,
        session: session,
        phoneNumber: AppConstants.demoAdminPhone,
      ));
      await tester.pump();

      // Auto-filled all 6 digits of demoAdminOtp ('999999') without auto-logging in.
      expect(find.text('9'), findsNWidgets(6));
      expect(auth.isLoggedIn, isFalse);
      expect(find.text('HOME_SCREEN'), findsNothing);

      // Typing 6 digits manually must NOT trigger auto-login either.
      await tester.enterText(find.byType(TextField), AppConstants.demoAdminOtp);
      await tester.pump();
      expect(auth.isLoggedIn, isFalse);
      expect(find.text('HOME_SCREEN'), findsNothing);

      // Tapping VERIFY triggers login and navigation.
      await tester.tap(find.text('VERIFY'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump(const Duration(milliseconds: 600));

      expect(auth.isLoggedIn, isTrue);
      expect(auth.isAdmin, isTrue);
      expect(find.text('HOME_SCREEN'), findsOneWidget);
    });

    testWidgets('user OTP auto-fills 123456 and logs in only when VERIFY is tapped',
        (tester) async {
      final auth = AuthService();
      late SessionService session;
      const userPhone = '+919876543210';
      await tester.runAsync(() async {
        session = SessionService();
        await session.registerUser(
          phone: userPhone,
          firstName: 'Demo',
          lastName: 'User',
          address: 'Jaipur',
        );
      });
      await auth.sendOTP(userPhone);

      await tester.pumpWidget(buildOtpHarness(
        auth: auth,
        session: session,
        phoneNumber: userPhone,
      ));
      await tester.pump();

      // Auto-filled 123456 without auto-logging in.
      for (final digit in ['1', '2', '3', '4', '5', '6']) {
        expect(find.text(digit), findsOneWidget);
      }
      expect(auth.isLoggedIn, isFalse);
      expect(find.text('HOME_SCREEN'), findsNothing);

      // Typing 6 digits manually must NOT auto-login.
      await tester.enterText(find.byType(TextField), AppConstants.demoUserOtp);
      await tester.pump();
      expect(auth.isLoggedIn, isFalse);

      // Tapping VERIFY logs in as non-admin user.
      await tester.tap(find.text('VERIFY'));
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump(const Duration(milliseconds: 600));

      expect(auth.isLoggedIn, isTrue);
      expect(auth.isAdmin, isFalse);
      expect(auth.activeCartKey, userPhone);
      expect(find.text('HOME_SCREEN'), findsOneWidget);
    });
  });
}

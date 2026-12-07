import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';
import 'config/theme.dart';
import 'app/routes.dart';
import 'providers/catalog_provider.dart';
import 'providers/cart_provider.dart';
import 'services/auth_service.dart';
import 'services/enquiry_service.dart';
import 'services/session_service_local.dart';
import 'services/cart_activity_service.dart';
import 'services/security_service.dart';
import 'services/sync_client.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  SecurityService().enableSecureMode();
  await SyncClient.instance.load();

  runApp(const VarsoApp());
}

class VarsoApp extends StatelessWidget {
  const VarsoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: SyncClient.instance),
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => CatalogProvider()),
        ChangeNotifierProvider(lazy: false, create: (_) => CartProvider()),
        ChangeNotifierProvider(lazy: false, create: (_) => EnquiryService()),
        ChangeNotifierProvider(lazy: false, create: (_) => SessionService()),
        ChangeNotifierProvider(lazy: false, create: (_) => CartActivityService()),
      ],
      child: MaterialApp(
          title: 'Varso - The Heritage Jewellery',
          debugShowCheckedModeBanner: false,
          scrollBehavior: const MaterialScrollBehavior().copyWith(
            dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse, PointerDeviceKind.trackpad, PointerDeviceKind.stylus}),
          theme: AppTheme.lightTheme,
          initialRoute: AppRoutes.splash,
          onGenerateRoute: AppRoutes.onGenerateRoute,
          builder: (context, child) {
            return SecureAppWrapper(child: child!);
          },
        ),
    );
  }
}

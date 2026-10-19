import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:provider/provider.dart';
import 'package:yi_app/Providers/cart_provider.dart';
import 'package:yi_app/Services/auth_api_service.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/notification_service.dart';
import 'package:yi_app/navigation_observer.dart';
import 'package:yi_app/app_theme.dart';
import 'package:yi_app/firebase_options.dart';
import 'package:yi_app/route_generator.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } on FirebaseException catch (exception) {
    debugPrint('Firebase initialization failed: ${exception.message}');
  } on PlatformException catch (exception) {
    debugPrint('Firebase initialization failed: ${exception.message}');
  }

  FirebaseMessaging.onBackgroundMessage(
    NotificationService.firebaseMessagingBackgroundHandler,
  );

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.white,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  final authTokenStorage = AuthTokenStorage();
  final savedSanctumToken = await authTokenStorage.readSanctumToken();
  final launchRoute = _deepLinkLaunchRoute(
    WidgetsBinding.instance.platformDispatcher.defaultRouteName,
  );
  var initialRoute = '/login';

  if (savedSanctumToken != null && savedSanctumToken.isNotEmpty) {
    initialRoute = '/home';
  }

  if (launchRoute != null) {
    initialRoute = launchRoute;
  }

  runApp(MainApp(initialRoute: initialRoute));
  unawaited(_completeStartup(savedSanctumToken));
}

Future<void> _completeStartup(String? savedSanctumToken) async {
  try {
    await NotificationService.instance.initialize();
    await NotificationService.instance.processPendingInitialNotification();
  } catch (exception) {
    debugPrint('Notification initialization failed: $exception');
  }

  if (savedSanctumToken == null || savedSanctumToken.isEmpty) return;

  final authTokenStorage = AuthTokenStorage();
  try {
    final response = await AuthApiService().profile(
      sanctumToken: savedSanctumToken,
    );
    final data = response.data;
    final responseData = data is Map ? data['data'] : null;
    final isLoggedIn = data is Map &&
        (data['success'] == true ||
            data['user'] is Map ||
            (responseData is Map && responseData['user'] is Map));

    if (!isLoggedIn) {
      await authTokenStorage.deleteSanctumToken();
      _redirectToLogin();
      return;
    }

    final profilePayload = AuthApiService().extractUserData(data);
    await NotificationService.instance.syncAuthenticatedSession(
      sanctumToken: savedSanctumToken,
      userData: profilePayload,
    );
  } on DioException catch (exception) {
    final statusCode = exception.response?.statusCode;
    if (statusCode == 401 || statusCode == 403) {
      await authTokenStorage.deleteSanctumToken();
      _redirectToLogin();
    }
  } catch (exception) {
    debugPrint('Laravel profile check failed: $exception');
  }
}

void _redirectToLogin() {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    NotificationService.instance.navigatorKey.currentState
        ?.pushNamedAndRemoveUntil('/login', (route) => false);
  });
}

String? _deepLinkLaunchRoute(String routeName) {
  final uri = Uri.tryParse(routeName);
  if (uri == null) return null;

  final isYiProductLink =
      uri.scheme == 'yi' && uri.host == 'product' && uri.path == '/detail';
  final isInternalProductRoute =
      uri.scheme.isEmpty && uri.path == '/product/detail';
  if (!isYiProductLink && !isInternalProductRoute) return null;

  final productId = uri.queryParameters['productId'] ??
      uri.queryParameters['product_id'] ??
      uri.queryParameters['id'];
  if (int.tryParse(productId ?? '') == null) return null;

  return routeName;
}

class MainApp extends StatefulWidget {
  const MainApp({super.key, required this.initialRoute});

  final String initialRoute;

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  late final CartProvider _cartProvider;

  @override
  void initState() {
    super.initState();
    _cartProvider = CartProvider();
  }

  @override
  void dispose() {
    _cartProvider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<CartProvider>.value(
      value: _cartProvider,
      child: MaterialApp(
        title: 'Yï',
        debugShowCheckedModeBanner: false,
        navigatorKey: NotificationService.instance.navigatorKey,
        navigatorObservers: [routeObserver],
        onGenerateRoute: AppRouter.generateRoute,
        initialRoute: widget.initialRoute,
        theme: AppTheme.appTHeme,
      ),
    );
  }
}

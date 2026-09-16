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

  await NotificationService.instance.initialize();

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
        initialRoute = '/login';
      } else {
        debugPrint('Profile data passed to notification sync: $data');
        final profilePayload = AuthApiService().extractUserData(data);
        await NotificationService.instance.syncAuthenticatedSession(
          sanctumToken: savedSanctumToken,
          userData: profilePayload,
        );
      }
    } on DioException catch (exception) {
      final statusCode = exception.response?.statusCode;
      if (statusCode == 401 || statusCode == 403) {
        await authTokenStorage.deleteSanctumToken();
        initialRoute = '/login';
      }
    } catch (exception) {
      debugPrint('Laravel profile check failed: $exception');
    }
  }

  if (launchRoute != null) {
    initialRoute = launchRoute;
  }

  runApp(MainApp(initialRoute: initialRoute));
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
  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.instance.processPendingInitialNotification();
    });
  }

  @override
  Widget build(BuildContext context) {
    precacheImage(const AssetImage("Assets/Images/gift.jpg"), context);

    return ChangeNotifierProvider(
      create: (_) => CartProvider(),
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

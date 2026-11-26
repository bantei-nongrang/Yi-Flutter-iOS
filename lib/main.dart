import 'dart:async';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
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
import 'package:yi_app/Models/product_detail_arguments.dart';
import 'package:yi_app/product_deep_link.dart';

final Set<String> _handledProductLinks = <String>{};
const _productLinkChannel = MethodChannel('com.example.yi_app/product_links');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await startApplication();
}

// Injectable startup boundaries let tests exercise recovery without native SDKs.
@visibleForTesting
Future<void> startApplication({
  Future<void> Function()? initializeFirebase,
  Future<void> Function()? startApp,
}) async {
  final initialize = initializeFirebase ??
      () async {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
        await FirebaseAppCheck.instance.activate(
          providerApple: const AppleAppAttestProvider(),
          providerAndroid: const AndroidPlayIntegrityProvider(),
        );
      };
  final continueStartup = startApp ?? _startApp;
  if (!await _initializeFirebase(initialize)) {
    runApp(_StartupRecoveryApp(
      initializeFirebase: initialize,
      startApp: continueStartup,
    ));
    return;
  }

  await continueStartup();
}

Future<bool> _initializeFirebase(Future<void> Function() initialize) async {
  try {
    await initialize();
    return true;
  } catch (_) {
    // Do not include SDK exception details or credentials in startup logs.
    debugPrint('Firebase initialization failed. Startup is waiting for retry.');
    return false;
  }
}

Future<void> _startApp() async {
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
  Uri? initialProductLink;
  try {
    final initialLink =
        await _productLinkChannel.invokeMethod<String>('getInitialLink');
    initialProductLink = Uri.tryParse(initialLink ?? '');
  } catch (exception) {
    debugPrint('Initial product link failed: $exception');
  }
  final launchRoute = productRouteFromUri(initialProductLink ?? Uri()) ??
      _deepLinkLaunchRoute(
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
  _productLinkChannel.setMethodCallHandler(_handleProductLinkCall);
  unawaited(_completeStartup(savedSanctumToken));
}

class _StartupRecoveryApp extends StatefulWidget {
  const _StartupRecoveryApp({
    required this.initializeFirebase,
    required this.startApp,
  });

  final Future<void> Function() initializeFirebase;
  final Future<void> Function() startApp;

  @override
  State<_StartupRecoveryApp> createState() => _StartupRecoveryAppState();
}

class _StartupRecoveryAppState extends State<_StartupRecoveryApp> {
  bool _retrying = false;

  Future<void> _retry() async {
    if (_retrying) return;
    setState(() => _retrying = true);
    final initialized = await _initializeFirebase(widget.initializeFirebase);
    if (!mounted) return;
    if (!initialized) {
      setState(() => _retrying = false);
      return;
    }
    await widget.startApp();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Yï',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.appTHeme,
      // Keep incoming product routes for normal startup after recovery.
      initialRoute: '/',
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppTheme.appTHeme.primaryColor,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.refresh_rounded, size: 40),
                    ),
                    const SizedBox(height: 28),
                    Text(
                      'Let’s try that again',
                      textAlign: TextAlign.center,
                      style: AppTheme.appTHeme.textTheme.displayMedium
                          ?.copyWith(fontSize: 26),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Yï couldn’t get started. Please try again in a moment.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16, color: Colors.black54),
                    ),
                    const SizedBox(height: 28),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _retrying ? null : _retry,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.appTHeme.primaryColor,
                          foregroundColor: Colors.black,
                          minimumSize: const Size.fromHeight(52),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: _retrying
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.black,
                                  semanticsLabel: 'Starting Yï',
                                ),
                              )
                            : const Text('Retry'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _handleProductLinkCall(MethodCall call) async {
  if (call.method != 'onProductLink' || call.arguments is! String) return;

  final uri = Uri.tryParse(call.arguments as String);
  if (uri != null) _openProductLink(uri);
}

void _openProductLink(Uri uri) {
  final productId = productIdFromUri(uri);
  if (productId == null || !_handledProductLinks.add(uri.toString())) return;

  WidgetsBinding.instance.addPostFrameCallback((_) {
    NotificationService.instance.navigatorKey.currentState?.pushNamed(
      '/product/detail',
      arguments: ProductDetailArguments(productId: productId),
    );
  });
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
  return uri == null ? null : productRouteFromUri(uri);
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

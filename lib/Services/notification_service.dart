import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:yi_app/Services/auth_api_service.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/firebase_options.dart';

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const AndroidNotificationChannel _androidChannel =
      AndroidNotificationChannel(
    'yi_notifications',
    'YÏ Notifications',
    description: 'Notifications from YÏ',
    importance: Importance.high,
  );

  static const List<String> _knownTopics = <String>[
    'all_users',
    'customers',
    'couriers',
    'admins',
  ];

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  final AuthApiService _authApiService = AuthApiService();
  final AuthTokenStorage _authTokenStorage = AuthTokenStorage();
  final Dio _dio = Dio();
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  bool _initialized = false;
  bool _localNotificationsReady = false;
  String? _currentRoleTopic;
  RemoteMessage? _initialMessage;
  StreamSubscription<String>? _fcmTokenSubscription;

  Future<void> initialize({
    GlobalKey<NavigatorState>? navigatorKey,
  }) async {
    if (navigatorKey != null) {
      _copyNavigatorKey(navigatorKey);
    }

    if (_initialized) {
      return;
    }

    await _requestPermissions();
    await _initializeLocalNotifications();
    await _configureForegroundPresentation();
    _configureMessageListeners();
    _fcmTokenSubscription ??= _messaging.onTokenRefresh.listen(
      (token) => unawaited(_syncRefreshedFcmToken(token)),
      onError: (Object error) {
        debugPrint('FCM token refresh listener failed: $error');
      },
    );
    final fcmToken = await getFcmToken();
    debugPrint(
      'NotificationService initialized. Has FCM token: '
      '${fcmToken != null && fcmToken.isNotEmpty}',
    );
    _initialMessage = await _messaging.getInitialMessage();

    _initialized = true;
  }

  Future<void> syncAuthenticatedSession({
    String? sanctumToken,
    Map<String, dynamic>? userData,
  }) async {
    final token = sanctumToken ?? await _authTokenStorage.readSanctumToken();
    if (token == null || token.isEmpty) {
      debugPrint('syncAuthenticatedSession skipped: missing sanctum token');
      return;
    }

    debugPrint(
      'syncAuthenticatedSession started. Has userData: ${userData != null}',
    );
    final resolvedUser = userData ?? await _fetchUserProfile(token);
    debugPrint('Resolved user profile: $resolvedUser');
    final roleTopic = _extractRoleTopic(resolvedUser);
    debugPrint('Detected role topic: $roleTopic');
    await _syncFcmToken(token);
    await _syncTopics(roleTopic);
  }

  Future<void> sendNotificationToTopic({
    required String topic,
    required String title,
    required String message,
  }) async {
    final sanitizedTopic = topic.trim();
    final sanitizedTitle = title.trim();
    final sanitizedMessage = message.trim();

    if (sanitizedTopic.isEmpty ||
        sanitizedTitle.isEmpty ||
        sanitizedMessage.isEmpty) {
      throw ArgumentError('topic, title, and message are required.');
    }

    final payload = {
      'topic': sanitizedTopic,
      'title': sanitizedTitle,
      'message': sanitizedMessage,
    };

    debugPrint('sendNotificationToTopic request: $payload');

    try {
      final response = await _dio.post(
        AuthApiService.sendNotificationUrl,
        data: payload,
        options: Options(
          headers: const {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
        ),
      );
      debugPrint(
        'sendNotificationToTopic response: '
        'status=${response.statusCode}, body=${response.data}',
      );
    } catch (exception) {
      debugPrint('sendNotificationToTopic failed: $exception');
      rethrow;
    }
  }

  Future<String?> getFcmToken() async {
    try {
      return await _messaging.getToken();
    } on FirebaseException catch (exception) {
      if (exception.code == 'apns-token-not-set') {
        debugPrint('FCM token unavailable until APNs registration completes.');
        return null;
      }
      rethrow;
    }
  }

  Future<void> _syncRefreshedFcmToken(String fcmToken) async {
    if (fcmToken.isEmpty) return;

    try {
      final sanctumToken = await _authTokenStorage.readSanctumToken();
      if (sanctumToken == null || sanctumToken.isEmpty) {
        debugPrint('FCM token refresh deferred until the user signs in.');
        return;
      }
      await _syncFcmToken(sanctumToken, fcmToken: fcmToken);
    } catch (exception) {
      debugPrint('Failed to sync refreshed FCM token: $exception');
    }
  }

  Future<void> _syncFcmToken(
    String sanctumToken, {
    String? fcmToken,
  }) async {
    final token = fcmToken ?? await getFcmToken();
    if (token == null || token.isEmpty) {
      debugPrint('Skipping FCM token sync: no FCM token is available.');
      return;
    }

    try {
      await _authApiService.updateFcmToken(
        sanctumToken: sanctumToken,
        deviceId: await _authTokenStorage.readOrCreateDeviceId(),
        fcmToken: token,
      );
      debugPrint('FCM token synced with the authenticated account.');
    } on DioException catch (exception) {
      debugPrint(
        'FCM token sync failed: '
        'type=${exception.type}, status=${exception.response?.statusCode}',
      );
    }
  }

  Future<void> handleLogout() async {
    _currentRoleTopic = null;

    for (final topic in _knownTopics) {
      if (topic != 'all_users') {
        await _unsubscribeFromTopic(topic);
      }
    }
  }

  Future<void> handleAccountDeletion() async {
    _initialMessage = null;
    _currentRoleTopic = null;
    // Unlike logout, deletion also removes the device token and all topics.
    // Propagate failures so cleanup can be retried without deleting again.
    await Future.wait<void>([
      for (final topic in _knownTopics) _messaging.unsubscribeFromTopic(topic),
      _messaging.deleteToken(),
      if (_localNotificationsReady) _localNotifications.cancelAll(),
    ]);
  }

  Future<void> processPendingInitialNotification() async {
    final message = _initialMessage;
    _initialMessage = null;

    if (message == null) return;
    await _handleNotificationTap(message.data);
  }

  Future<void> _requestPermissions() async {
    try {
      await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
    } catch (exception) {
      debugPrint('Firebase Messaging permission request failed: $exception');
    }

    try {
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (exception) {
      debugPrint('Local notification permission request failed: $exception');
    }
  }

  Future<void> _initializeLocalNotifications() async {
    if (_localNotificationsReady) return;

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _localNotifications.initialize(
      const InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      ),
      onDidReceiveNotificationResponse: (response) async {
        await _handlePayloadString(response.payload);
      },
    );

    final androidImplementation =
        _localNotifications.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidImplementation?.createNotificationChannel(_androidChannel);

    _localNotificationsReady = true;
  }

  Future<void> _configureForegroundPresentation() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;

    try {
      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (exception) {
      debugPrint(
        'Failed to configure iOS foreground notification presentation: $exception',
      );
    }
  }

  void _configureMessageListeners() {
    FirebaseMessaging.onMessage.listen((message) {
      unawaited(_showForegroundNotification(message));
    });

    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      unawaited(_handleNotificationTap(message.data));
    });
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    final notification = message.notification;
    final title = notification?.title?.trim().isNotEmpty == true
        ? notification!.title!.trim()
        : _extractString(message.data, const ['title', 'notification_title']) ??
            'YÏ';
    final body = notification?.body?.trim().isNotEmpty == true
        ? notification!.body!.trim()
        : _extractString(message.data, const ['body', 'notification_body']) ??
            'You have a new notification.';

    final payload = jsonEncode(message.data);

    await _localNotifications.show(
      message.hashCode,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _androidChannel.id,
          _androidChannel.name,
          channelDescription: _androidChannel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      payload: payload,
    );
  }

  Future<void> _handleNotificationTap(Map<String, dynamic> data) async {
    final route = _extractRoute(data);
    if (route == null || route.isEmpty) {
      return;
    }

    final navigator = navigatorKey.currentState;
    if (navigator == null) {
      return;
    }

    navigator.pushNamedAndRemoveUntil(
      route,
      (route) => false,
      arguments: _extractRouteArguments(data),
    );
  }

  Future<void> _handlePayloadString(String? payload) async {
    if (payload == null || payload.isEmpty) return;

    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map) {
        await _handleNotificationTap(Map<String, dynamic>.from(decoded));
      }
    } catch (exception) {
      debugPrint('Failed to decode notification payload: $exception');
    }
  }

  Future<Map<String, dynamic>?> _fetchUserProfile(String sanctumToken) async {
    try {
      final response = await _authApiService.profile(
        sanctumToken: sanctumToken,
      );
      debugPrint(
        'User profile response: status=${response.statusCode}, body=${response.data}',
      );
      final profileData = response.data;
      if (profileData is Map) {
        final user = profileData['user'];
        if (user is Map) {
          return Map<String, dynamic>.from(user);
        }

        final data = profileData['data'];
        if (data is Map) {
          final nestedUser = data['user'];
          if (nestedUser is Map) {
            return Map<String, dynamic>.from(nestedUser);
          }

          return Map<String, dynamic>.from(data);
        }

        return Map<String, dynamic>.from(profileData);
      }
    } on DioException catch (exception) {
      debugPrint(
        'Profile lookup for notification sync failed: '
        'type=${exception.type}, status=${exception.response?.statusCode}, '
        'response=${exception.response?.data}, error=$exception',
      );
    }

    return null;
  }

  Future<void> _syncTopics(String? roleTopic) async {
    final fcmToken = await getFcmToken();
    if (fcmToken == null || fcmToken.isEmpty) {
      debugPrint('Skipping FCM topic sync: no FCM token is available.');
      return;
    }

    final normalizedRoleTopic = _normalizeTopic(roleTopic);
    final effectiveRoleTopic = normalizedRoleTopic ?? _currentRoleTopic;
    if (normalizedRoleTopic == null && _currentRoleTopic != null) {
      debugPrint(
        'No new role topic detected. Preserving existing topic: $_currentRoleTopic',
      );
    }
    final topics = <String>{'all_users'};

    if (effectiveRoleTopic != null) {
      topics.add(effectiveRoleTopic);
    }

    for (final topic in _knownTopics) {
      final shouldStaySubscribed = topics.contains(topic);
      if (shouldStaySubscribed) {
        await _subscribeToTopic(topic);
      } else {
        await _unsubscribeFromTopic(topic);
      }
    }

    _currentRoleTopic = effectiveRoleTopic;
    debugPrint('Topic sync complete. Current role topic: $_currentRoleTopic');
  }

  String? _extractRoleTopic(Map<String, dynamic>? userData) {
    if (userData == null) {
      debugPrint('_extractRoleTopic called with null userData');
      return null;
    }

    final valuesToCheck = <dynamic>[
      userData['role'],
      userData['user_role'],
      userData['type'],
      userData['account_type'],
      userData['userType'],
      userData['role_name'],
    ];

    for (final value in valuesToCheck) {
      final topic = _normalizeTopic(value?.toString());
      if (topic != null) {
        debugPrint(
            'Role candidate "${value?.toString()}" mapped to topic "$topic"');
        return topic;
      }
    }

    final nestedUser = userData['user'];
    if (nestedUser is Map) {
      return _extractRoleTopic(Map<String, dynamic>.from(nestedUser));
    }

    final nestedData = userData['data'];
    if (nestedData is Map) {
      return _extractRoleTopic(Map<String, dynamic>.from(nestedData));
    }

    return null;
  }

  String? _normalizeTopic(String? value) {
    final normalized = value?.trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) {
      return null;
    }

    if (normalized == 'admin' || normalized == 'admins') {
      debugPrint('Normalizing topic "$value" -> admins');
      return 'admins';
    }

    if (normalized == 'courier' ||
        normalized == 'couriers' ||
        normalized == 'driver' ||
        normalized == 'delivery') {
      debugPrint('Normalizing topic "$value" -> couriers');
      return 'couriers';
    }

    if (normalized == 'customer' ||
        normalized == 'customers' ||
        normalized == 'user' ||
        normalized == 'users' ||
        normalized == 'client' ||
        normalized == 'shopper') {
      debugPrint('Normalizing topic "$value" -> customers');
      return 'customers';
    }

    if (normalized == 'all_users') {
      debugPrint('Normalizing topic "$value" -> all_users');
      return 'all_users';
    }

    debugPrint('Unknown role/topic value "$value" could not be normalized');
    return null;
  }

  String? _extractRoute(Map<String, dynamic> data) {
    final route = _extractString(data, const [
      'route',
      'screen',
      'click_action',
      'target',
    ]);

    final normalizedRoute = route?.trim();
    if (normalizedRoute != null && normalizedRoute.isNotEmpty) {
      return normalizedRoute;
    }

    final type = _extractString(data, const ['type']);
    switch (type?.toLowerCase()) {
      case 'order':
      case 'payment':
        return '/order';
      default:
        if (_hasOrderRouteData(data)) {
          return '/order';
        }
        return null;
    }
  }

  Object? _extractRouteArguments(Map<String, dynamic> data) {
    final rawArguments =
        data['route_args'] ?? data['arguments'] ?? data['args'];

    if (rawArguments is Map) {
      return Map<String, dynamic>.from(rawArguments);
    }

    if (rawArguments is String && rawArguments.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawArguments);
        if (decoded is Map) {
          return Map<String, dynamic>.from(decoded);
        }
      } catch (exception) {
        debugPrint('Failed to decode notification arguments: $exception');
      }
    }

    final orderNo = _extractString(data, const ['order_no', 'orderNo']);
    final orderId = _extractString(data, const ['order_id', 'orderId']);
    final orderDetailId = _extractString(
      data,
      const ['order_detail_id', 'orderDetailId'],
    );
    final paymentId = _extractString(data, const ['payment_id', 'paymentId']);
    final type = _extractString(data, const ['type']);

    if (orderNo != null ||
        orderId != null ||
        orderDetailId != null ||
        paymentId != null ||
        type != null) {
      return {
        if (type != null) 'type': type,
        if (orderNo != null) 'order_no': orderNo,
        if (orderId != null) 'order_id': orderId,
        if (orderDetailId != null) 'order_detail_id': orderDetailId,
        if (paymentId != null) 'payment_id': paymentId,
      };
    }

    return null;
  }

  String? _extractString(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value != null) {
        final text = value.toString().trim();
        if (text.isNotEmpty) return text;
      }
    }

    return null;
  }

  bool _hasOrderRouteData(Map<String, dynamic> data) {
    return _extractString(data, const [
              'order_detail_id',
              'orderDetailId',
              'order_id',
              'orderId',
              'order_no',
              'orderNo',
            ]) !=
        null;
  }

  void _copyNavigatorKey(GlobalKey<NavigatorState> source) {
    if (identical(source, navigatorKey)) {
      return;
    }

    navigatorKey.currentState?.overlay?.context;
  }

  Future<void> _subscribeToTopic(String topic) async {
    try {
      debugPrint('Subscribing to FCM topic: $topic');
      await _messaging.subscribeToTopic(topic);
      debugPrint('Subscribed to FCM topic: $topic');
    } catch (exception) {
      debugPrint('Failed to subscribe to FCM topic "$topic": $exception');
      rethrow;
    }
  }

  Future<void> _unsubscribeFromTopic(String topic) async {
    try {
      debugPrint('Unsubscribing from FCM topic: $topic');
      await _messaging.unsubscribeFromTopic(topic);
      debugPrint('Unsubscribed from FCM topic: $topic');
    } catch (exception) {
      debugPrint('Failed to unsubscribe from FCM topic "$topic": $exception');
      rethrow;
    }
  }

  @pragma('vm:entry-point')
  static Future<void> firebaseMessagingBackgroundHandler(
    RemoteMessage message,
  ) async {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      debugPrint('Background notification received: ${message.messageId}');
    } catch (exception) {
      debugPrint('Background notification handling failed: $exception');
    }
  }
}

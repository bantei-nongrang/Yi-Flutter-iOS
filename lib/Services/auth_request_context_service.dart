import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/notification_service.dart';

class AuthRequestContext {
  const AuthRequestContext({
    required this.deviceId,
    required this.fcmToken,
    required this.deviceType,
  });

  final String deviceId;
  final String fcmToken;
  final String deviceType;
}

class AuthRequestContextService {
  AuthRequestContextService({
    AuthTokenStorage? authTokenStorage,
    NotificationService? notificationService,
  })  : _authTokenStorage = authTokenStorage ?? AuthTokenStorage(),
        _notificationService = notificationService ?? NotificationService.instance;

  final AuthTokenStorage _authTokenStorage;
  final NotificationService _notificationService;

  Future<AuthRequestContext> build() async {
    final deviceId = await _authTokenStorage.readOrCreateDeviceId();
    final fcmToken = await _notificationService.getFcmToken();
    final deviceType = _resolveDeviceType();

    debugPrint('Auth request context deviceId: $deviceId');
    debugPrint('Auth request context deviceType: $deviceType');
    debugPrint('Auth request context FCM token: $fcmToken');

    if (fcmToken == null || fcmToken.isEmpty) {
      throw StateError(
        'Unable to read FCM token. Please allow notifications and try again.',
      );
    }

    return AuthRequestContext(
      deviceId: deviceId,
      fcmToken: fcmToken,
      deviceType: deviceType,
    );
  }

  String _resolveDeviceType() {
    if (kIsWeb) {
      return 'web';
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
        return 'ios';
      case TargetPlatform.android:
        return 'android';
      case TargetPlatform.fuchsia:
      case TargetPlatform.linux:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
        return 'web';
    }
  }
}

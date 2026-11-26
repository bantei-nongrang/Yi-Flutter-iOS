import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class AuthApiService {
  AuthApiService({Dio? dio}) : _dio = dio ?? Dio();

  static const String apiBaseUrl = String.fromEnvironment(
    'LARAVEL_API_BASE_URL',
    // defaultValue: 'http://192.168.0.209:8000/api',
    defaultValue: 'https://yiadmin.com/api',
  );

  static const String registerUrl = String.fromEnvironment(
    'LARAVEL_REGISTER_URL',
    defaultValue: '$apiBaseUrl/auth/login',
  );

  static const String profileUrl = String.fromEnvironment(
    'LARAVEL_PROFILE_URL',
    defaultValue: '$apiBaseUrl/auth/profile',
  );

  static const String logoutUrl = String.fromEnvironment(
    'LARAVEL_LOGOUT_URL',
    defaultValue: '$apiBaseUrl/auth/logout',
  );

  static const String deviceTokenUrl = String.fromEnvironment(
    'LARAVEL_DEVICE_TOKEN_URL',
    defaultValue: '$apiBaseUrl/auth/device-token',
  );

  static const String sendNotificationUrl = String.fromEnvironment(
    'LARAVEL_SEND_NOTIFICATION_URL',
    defaultValue: '$apiBaseUrl/send-notification',
  );

  final Dio _dio;

  Future<void> deleteAccount({required String sanctumToken}) async {
    try {
      final response = await _dio.post<dynamic>(
        '$apiBaseUrl/customer/delete-account',
        options: _authOptions(sanctumToken).copyWith(
          sendTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 30),
          followRedirects: false,
        ),
      );
      final code = response.statusCode ?? 0;
      final body = response.data;
      if (code < 200 ||
          code >= 300 ||
          code == 202 ||
          body is! Map ||
          body['success'] != true) {
        throw DioException(
          requestOptions: response.requestOptions,
          response: response,
          type: DioExceptionType.badResponse,
          message: 'Account deletion was not confirmed.',
        );
      }
      _logDeletionResponse(response);
    } on DioException catch (error) {
      _logDeletionResponse(error.response, failure: error.type);
      rethrow;
    }
  }

  void _logDeletionResponse(Response<dynamic>? response,
      {DioExceptionType? failure}) {
    if (!kDebugMode) return;
    final body = response?.data;
    // Log only allowlisted metadata; raw messages and payloads may contain
    // tokens, personal information or server stack traces.
    final success =
        body is Map && body['success'] is bool ? body['success'] as bool : null;
    debugPrint(
      'Delete account POST /customer/delete-account: '
      'HTTP ${response?.statusCode ?? "unavailable"}; '
      'responseIsObject=${body is Map}; success=$success; '
      'hasErrors=${body is Map && body['errors'] != null}; '
      'failure=${failure?.name ?? "none"}',
    );
  }

  Future<Response<dynamic>> registerUser({
    required String name,
    required String idToken,
    required String phone,
    required String deviceId,
    required String? fcmToken,
    required String deviceType,
  }) {
    return _dio.post(
      registerUrl,
      data: {
        'name': name,
        'id_token': idToken,
        'firebase_token': idToken,
        'phone': phone,
        'device_id': deviceId,
        if (fcmToken != null && fcmToken.isNotEmpty) 'fcm_token': fcmToken,
        'device_type': deviceType,
      },
      options: _firebaseAuthOptions(idToken),
    );
  }

  Future<Response<dynamic>> loginUser({
    required String idToken,
    required String name,
    required String phone,
    required String deviceId,
    required String? fcmToken,
    required String deviceType,
  }) {
    return _dio.post(
      registerUrl,
      data: {
        'id_token': idToken,
        'firebase_token': idToken,
        'name': name,
        'phone': phone,
        'device_id': deviceId,
        if (fcmToken != null && fcmToken.isNotEmpty) 'fcm_token': fcmToken,
        'device_type': deviceType,
      },
      options: _firebaseAuthOptions(idToken),
    );
  }

  Future<Response<dynamic>> profile({
    required String sanctumToken,
  }) {
    return _dio.get(
      profileUrl,
      options: _authOptions(sanctumToken),
    );
  }

  Future<Response<dynamic>> updateProfile({
    required String sanctumToken,
    required String name,
    String? email,
  }) {
    return _dio.put(
      profileUrl,
      data: {
        'name': name,
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      },
      options: _authOptions(sanctumToken),
    );
  }

  Future<Response<dynamic>> logout({
    required String sanctumToken,
  }) {
    return _dio.post(
      logoutUrl,
      options: _authOptions(sanctumToken),
    );
  }

  Future<Response<dynamic>> updateFcmToken({
    required String sanctumToken,
    required String deviceId,
    required String fcmToken,
  }) {
    return _dio.put(
      deviceTokenUrl,
      data: {
        'device_id': deviceId,
        'fcm_token': fcmToken,
      },
      options: _authOptions(sanctumToken),
    );
  }

  Map<String, dynamic>? extractUserData(dynamic responseData) {
    if (responseData is! Map) return null;

    final user = responseData['user'];
    if (user is Map) {
      return Map<String, dynamic>.from(user);
    }

    final data = responseData['data'];
    if (data is Map) {
      final nestedUser = data['user'];
      if (nestedUser is Map) {
        return Map<String, dynamic>.from(nestedUser);
      }

      return Map<String, dynamic>.from(data);
    }

    return Map<String, dynamic>.from(responseData);
  }

  String? extractSanctumToken(dynamic responseData) {
    if (responseData is! Map) return null;

    final token = responseData['token'] ??
        responseData['access_token'] ??
        responseData['sanctum_token'] ??
        responseData['plainTextToken'];

    if (token != null) return token.toString();

    final data = responseData['data'];
    if (data is Map) {
      return data['token']?.toString() ??
          data['access_token']?.toString() ??
          data['sanctum_token']?.toString() ??
          data['plainTextToken']?.toString();
    }

    return null;
  }

  bool responseNeedsName(dynamic responseData) {
    if (responseData is! Map) return false;

    final needsName = responseData['needs_name'] ??
        responseData['needsName'] ??
        responseData['requires_name'] ??
        responseData['requiresName'] ??
        responseData['is_new_user'] ??
        responseData['isNewUser'];

    if (needsName == true) return true;

    final data = responseData['data'];
    if (data is Map && responseNeedsName(data)) return true;

    final user = responseData['user'] ?? (data is Map ? data['user'] : null);
    if (user is Map && user.containsKey('name')) {
      final name = user['name']?.toString().trim() ?? '';
      return name.isEmpty;
    }

    if (data is Map && data.containsKey('name')) {
      final name = data['name']?.toString().trim() ?? '';
      return name.isEmpty;
    }

    return false;
  }

  bool exceptionNeedsName(DioException exception) {
    final statusCode = exception.response?.statusCode;
    final responseData = exception.response?.data;

    if (responseNeedsName(responseData)) return true;

    if (statusCode == 404 || statusCode == 409 || statusCode == 422) {
      final message = responseData is Map
          ? responseData['message']?.toString().toLowerCase()
          : null;
      return message?.contains('name') == true ||
          message?.contains('new user') == true ||
          message?.contains('register') == true;
    }

    return false;
  }

  Options _authOptions(String sanctumToken) {
    return Options(
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $sanctumToken',
      },
    );
  }

  Options _firebaseAuthOptions(String idToken) {
    return Options(
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $idToken',
        'X-Firebase-Token': idToken,
      },
    );
  }
}

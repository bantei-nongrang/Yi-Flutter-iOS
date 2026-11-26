import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yi_app/Services/auth_api_service.dart';

void main() {
  Future<Map<String, dynamic>> loginPayload({String? fcmToken}) async {
    final dio = Dio();
    late Map<String, dynamic> payload;
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      payload = Map<String, dynamic>.from(options.data as Map);
      handler.resolve(Response<dynamic>(
        requestOptions: options,
        statusCode: 200,
        data: const <String, dynamic>{},
      ));
    }));

    await AuthApiService(dio: dio).loginUser(
      idToken: 'test-id-token',
      name: '',
      phone: '1234567890',
      deviceId: 'test-device',
      fcmToken: fcmToken,
      deviceType: 'ios',
    );
    return payload;
  }

  test('omits FCM token when unavailable', () async {
    final payload = await loginPayload();
    expect(payload.containsKey('fcm_token'), isFalse);
  });

  test('includes FCM token when available', () async {
    final payload = await loginPayload(fcmToken: 'test-fcm-token');
    expect(payload['fcm_token'], 'test-fcm-token');
  });

  test('updates FCM token for an authenticated device', () async {
    final dio = Dio();
    late RequestOptions request;
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      request = options;
      handler.resolve(Response<dynamic>(
        requestOptions: options,
        statusCode: 200,
        data: const <String, dynamic>{'success': true},
      ));
    }));

    await AuthApiService(dio: dio).updateFcmToken(
      sanctumToken: 'test-sanctum-token',
      deviceId: 'test-device',
      fcmToken: 'test-fcm-token',
    );

    expect(request.method, 'PUT');
    expect(request.path, AuthApiService.deviceTokenUrl);
    expect(request.data, {
      'device_id': 'test-device',
      'fcm_token': 'test-fcm-token',
    });
    expect(request.headers['Authorization'], 'Bearer test-sanctum-token');
  });
}

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yi_app/Services/auth_api_service.dart';

void main() {
  Future<void> request(int status, dynamic body) {
    final dio = Dio();
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      expect(options.method, 'POST');
      expect(
          options.path, '${AuthApiService.apiBaseUrl}/customer/delete-account');
      expect(options.headers['Authorization'], 'Bearer test-token');
      handler.resolve(Response<dynamic>(
        requestOptions: options,
        statusCode: status,
        data: body,
      ));
    }));
    return AuthApiService(dio: dio).deleteAccount(sanctumToken: 'test-token');
  }

  test('Accepts explicitly confirmed JSON deletion', () async {
    await request(200, {'success': true});
    await expectLater(request(204, null), throwsA(isA<DioException>()));
  });

  test('Rejects HTTP failures even if the client resolves them', () async {
    for (final status in [202, 401, 403, 404, 405, 422, 500]) {
      await expectLater(
          request(status, {'success': true}), throwsA(isA<DioException>()));
    }
  });

  test('Rejects unsuccessful bodies and unexpected HTML', () async {
    for (final body in [
      {},
      null,
      {'message': 'Deleted'},
      {'status': 'success'},
      {'success': 'true'},
      {'success': 1},
      {'success': false},
      {'success': 0},
      {'success': 'false'},
      {'status': false},
      {'status': 'error'},
      {'status': 'failed'},
      {
        'errors': {'account': 'Cannot delete'}
      },
      '<html>Login</html>',
    ]) {
      await expectLater(request(200, body), throwsA(isA<DioException>()));
    }
  });

  test('Propagates network failure', () async {
    final dio = Dio();
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      handler.reject(DioException(
          requestOptions: options, type: DioExceptionType.connectionError));
    }));
    await expectLater(
      AuthApiService(dio: dio).deleteAccount(sanctumToken: 'test-token'),
      throwsA(isA<DioException>()),
    );
  });
}

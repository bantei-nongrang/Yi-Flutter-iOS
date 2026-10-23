import 'package:dio/dio.dart';
import 'package:yi_app/Services/auth_api_service.dart';

class SuggestionApiService {
  SuggestionApiService({Dio? dio}) : _dio = dio ?? Dio();

  /// Override this with --dart-define when the deployed API uses a different
  /// authenticated suggestion route.
  static const String suggestionUrl = String.fromEnvironment(
    'LARAVEL_SUGGESTION_URL',
    defaultValue: '${AuthApiService.apiBaseUrl}/suggestions',
  );

  final Dio _dio;

  Future<Response<dynamic>> submitSuggestion({
    required String sanctumToken,
    required String description,
  }) {
    return _dio.post(
      suggestionUrl,
      data: {'description': description},
      options: Options(
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $sanctumToken',
        },
      ),
    );
  }
}

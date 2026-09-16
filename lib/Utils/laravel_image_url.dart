import 'package:yi_app/Services/auth_api_service.dart';

/// Turns Laravel's relative `Storage::url()` values into URLs Flutter can load.
String? resolveLaravelImageUrl(dynamic value) {
  final path = value?.toString().trim();
  if (path == null || path.isEmpty) return null;

  final uri = Uri.tryParse(path);
  if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
    return path;
  }

  final apiUri = Uri.parse(AuthApiService.apiBaseUrl);
  return apiUri
      .replace(path: path.startsWith('/') ? path : '/$path', query: null)
      .toString();
}

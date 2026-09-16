import 'package:dio/dio.dart';
import 'package:yi_app/Models/home_screen_section_model.dart';
import 'package:yi_app/Services/auth_api_service.dart';

class HomeScreenSectionApiService {
  HomeScreenSectionApiService({Dio? dio}) : _dio = dio ?? Dio();

  static const String homeScreenSectionsUrl = String.fromEnvironment(
    'LARAVEL_HOME_SCREEN_SECTIONS_URL',
    defaultValue: '${AuthApiService.apiBaseUrl}/home-screen-section',
  );

  final Dio _dio;

  Future<List<HomeScreenSectionModel>> fetchSections() async {
    final response = await _dio.get(
      homeScreenSectionsUrl,
      options: Options(
        headers: {
          'Accept': 'application/json',
        },
      ),
    );

    final responseData = response.data;
    final sectionsData = responseData is Map ? responseData['data'] : null;

    if (sectionsData is! List) {
      return [];
    }

    return sectionsData
        .whereType<Map>()
        .map((json) => HomeScreenSectionModel.fromJson(
              Map<dynamic, dynamic>.from(json),
            ))
        .where((section) =>
            section.heading.isNotEmpty && section.subcategories.isNotEmpty)
        .toList();
  }
}

import 'package:dio/dio.dart';
import 'package:yi_app/Models/category_model.dart';
import 'package:yi_app/Services/auth_api_service.dart';

class CategoryApiService {
  CategoryApiService({Dio? dio}) : _dio = dio ?? Dio();

  static const String categoriesUrl = String.fromEnvironment(
    'LARAVEL_CATEGORIES_URL',
    defaultValue: '${AuthApiService.apiBaseUrl}/categories-details',
  );

  final Dio _dio;

  Future<List<CategoryModel>> fetchCategories() async {
    final response = await _dio.get(
      categoriesUrl,
      options: Options(
        headers: {
          'Accept': 'application/json',
        },
      ),
    );

    final responseData = response.data;
    final categoriesData = responseData is Map ? responseData['data'] : null;

    if (categoriesData is! List) {
      return [];
    }

    return categoriesData
        .whereType<Map>()
        .map(CategoryModel.fromJson)
        .where((category) => category.categoryName.isNotEmpty)
        .toList();
  }
}

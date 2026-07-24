import 'package:dio/dio.dart';
import 'package:yi_app/Models/sub_category_model.dart';
import 'package:yi_app/Services/auth_api_service.dart';

class SubCategoryApiService {
  SubCategoryApiService({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  String _subCategoriesUrl(int categoryId) {
    return '${AuthApiService.apiBaseUrl}/categories/$categoryId/subcategories';
  }

  Future<List<SubCategoryModel>> fetchSubCategories(int categoryId) async {
    final response = await _dio.get(
      _subCategoriesUrl(categoryId),
      options: Options(
        headers: {
          'Accept': 'application/json',
        },
      ),
    );

    final responseData = response.data;
    final subCategoriesData = responseData is Map ? responseData['data'] : null;

    if (subCategoriesData is! List) {
      return [];
    }

    return subCategoriesData
        .whereType<Map>()
        .map(SubCategoryModel.fromJson)
        .where((subcategory) => subcategory.subcategoryName.isNotEmpty)
        .toList();
  }
}

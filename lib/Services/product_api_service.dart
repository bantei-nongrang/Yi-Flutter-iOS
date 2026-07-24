import 'package:dio/dio.dart';
import 'package:yi_app/Models/product_detail_model.dart';
import 'package:yi_app/Models/product_list_item_model.dart';
import 'package:yi_app/Services/auth_api_service.dart';

class ProductApiService {
  ProductApiService({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  Future<List<ProductListItemModel>> fetchProductsBySubCategory(
    int subCategoryId,
  ) async {
    final response = await _dio.get(
      '${AuthApiService.apiBaseUrl}/subcategories/$subCategoryId/products',
      options: _jsonOptions(),
    );

    final responseData = response.data;
    final productsData = responseData is Map ? responseData['data'] : null;

    if (productsData is! List) {
      return [];
    }

    return productsData
        .whereType<Map>()
        .map(ProductListItemModel.fromJson)
        .where((product) => product.productName.isNotEmpty)
        .toList();
  }

  Future<List<ProductListItemModel>> searchProducts(String search) async {
    final response = await _dio.get(
      '${AuthApiService.apiBaseUrl}/search_products',
      queryParameters: {'search': search},
      options: _jsonOptions(),
    );

    return _readProducts(response.data);
  }

  Future<List<ProductListItemModel>> sortProducts(String sortBy) async {
    final response = await _dio.get(
      '${AuthApiService.apiBaseUrl}/products-sort',
      queryParameters: {'sort_by': sortBy},
      options: _jsonOptions(),
    );

    return _readProducts(response.data);
  }

  Future<ProductDetailModel> fetchProductDetail(int productId) async {
    final response = await _dio.get(
      '${AuthApiService.apiBaseUrl}/products/$productId',
      options: _jsonOptions(),
    );

    final responseData = response.data;
    final productData = responseData is Map ? responseData['data'] : null;

    if (productData is Map) {
      return ProductDetailModel.fromJson(productData);
    }

    return ProductDetailModel.fromJson(const {});
  }

  Options _jsonOptions() {
    return Options(
      headers: {
        'Accept': 'application/json',
      },
    );
  }

  List<ProductListItemModel> _readProducts(dynamic responseData) {
    final productsData =
        responseData is Map ? responseData['data'] : responseData;

    if (productsData is! List) {
      return [];
    }

    return productsData
        .whereType<Map>()
        .map((json) => ProductListItemModel.fromJson(
              Map<dynamic, dynamic>.from(json),
            ))
        .where((product) => product.productName.isNotEmpty)
        .toList();
  }
}

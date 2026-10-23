import 'package:dio/dio.dart';
import 'package:yi_app/Models/brand_filter_model.dart';
import 'package:yi_app/Models/product_detail_model.dart';
import 'package:yi_app/Models/product_list_item_model.dart';
import 'package:yi_app/Services/auth_api_service.dart';
import 'package:yi_app/Services/product_cache_service.dart';

class ProductApiService {
  ProductApiService({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  Future<List<ProductListItemModel>> fetchProductsBySubCategory(
    int subCategoryId, {
    String? sortBy,
    int? brandId,
  }) async {
    final responseData = await ProductCacheService.instance.getOrFetch(
      // Version this entry after adding rating support to list payloads. Older
      // cached responses can predate the rating fields used by product cards.
      'subcategory:v2:$subCategoryId:sort:${sortBy ?? ''}:brand:${brandId ?? ''}',
      maxAge: const Duration(minutes: 10),
      fetch: () async => (await _dio.get(
        '${AuthApiService.apiBaseUrl}/subcategories/$subCategoryId/products',
        queryParameters: {
          if (sortBy != null && sortBy.isNotEmpty) 'sort_by': sortBy,
          if (brandId != null && brandId > 0) 'brand_id': brandId,
        },
        options: _jsonOptions(),
      ))
          .data,
    );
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

  Future<List<BrandFilterModel>> fetchBrandsBySubCategory(
    int subCategoryId,
  ) async {
    final responseData = await ProductCacheService.instance.getOrFetch(
      'brands:$subCategoryId',
      maxAge: const Duration(hours: 1),
      fetch: () async => (await _dio.get(
        '${AuthApiService.apiBaseUrl}/subcategories/$subCategoryId/brands',
        options: _jsonOptions(),
      ))
          .data,
    );
    final brandsData = responseData is Map ? responseData['data'] : null;

    if (brandsData is! List) {
      return [];
    }

    return brandsData
        .whereType<Map>()
        .map((json) => BrandFilterModel.fromJson(
              Map<dynamic, dynamic>.from(json),
            ))
        .where((brand) => brand.id > 0 && brand.brandName.isNotEmpty)
        .toList();
  }

  Future<List<ProductListItemModel>> searchProducts(String search) async {
    final normalizedSearch = search.trim().toLowerCase();
    final responseData = await ProductCacheService.instance.getOrFetch(
      // Keep caching, but start search from a response with rating metadata.
      'search:v2:$normalizedSearch',
      maxAge: const Duration(minutes: 5),
      fetch: () async => (await _dio.get(
        '${AuthApiService.apiBaseUrl}/search_products',
        queryParameters: {'search': search},
        options: _jsonOptions(),
      ))
          .data,
    );
    return _readProducts(responseData);
  }

  Future<List<ProductListItemModel>> sortProducts(String sortBy) async {
    final responseData = await ProductCacheService.instance.getOrFetch(
      'all-products-sort:v2:$sortBy',
      maxAge: const Duration(minutes: 10),
      fetch: () async => (await _dio.get(
        '${AuthApiService.apiBaseUrl}/products-sort',
        queryParameters: {'sort_by': sortBy},
        options: _jsonOptions(),
      ))
          .data,
    );
    return _readProducts(responseData);
  }

  Future<ProductDetailModel> fetchProductDetail(int productId) async {
    final responseData = await ProductCacheService.instance.getOrFetch(
      'detail:$productId',
      maxAge: const Duration(minutes: 15),
      fetch: () async => (await _dio.get(
        '${AuthApiService.apiBaseUrl}/products/$productId',
        options: _jsonOptions(),
      ))
          .data,
    );
    final productData = responseData is Map ? responseData['data'] : null;

    if (productData is Map) {
      return ProductDetailModel.fromJson(productData);
    }

    return ProductDetailModel.fromJson(const {});
  }

  Future<void> invalidateProductDetail(int productId) {
    return ProductCacheService.instance.invalidate('detail:$productId');
  }

  Future<Response<dynamic>> submitProductReview({
    required String sanctumToken,
    required int productId,
    required int rating,
    String? review,
  }) {
    return _dio.post(
      '${AuthApiService.apiBaseUrl}/product-reviews',
      data: {
        'product_id': productId,
        'rating': rating,
        if (review != null && review.trim().isNotEmpty) 'review': review.trim(),
      },
      options: _authJsonOptions(sanctumToken),
    );
  }

  Future<Response<dynamic>> updateProductReview({
    required String sanctumToken,
    required int productId,
    required int rating,
    String? review,
  }) {
    return _dio.post(
      '${AuthApiService.apiBaseUrl}/product-reviews',
      data: {
        'product_id': productId,
        'rating': rating,
        if (review != null && review.trim().isNotEmpty) 'review': review.trim(),
      },
      options: _authJsonOptions(sanctumToken),
    );
  }

  Future<Response<dynamic>> deleteProductReview({
    required String sanctumToken,
    required int reviewId,
  }) {
    return _dio.delete(
      '${AuthApiService.apiBaseUrl}/delete/rating_and_review/$reviewId',
      options: _authJsonOptions(sanctumToken),
    );
  }

  Options _jsonOptions() {
    return Options(
      headers: {
        'Accept': 'application/json',
      },
    );
  }

  Options _authJsonOptions(String sanctumToken) {
    return Options(
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $sanctumToken',
      },
    );
  }

  List<ProductListItemModel> _readProducts(dynamic responseData) {
    final productsData = responseData is Map
        ? responseData['data'] ??
            responseData['products'] ??
            responseData['items']
        : responseData;

    if (productsData is! List) {
      return [];
    }

    return productsData
        .whereType<Map>()
        .map((json) => ProductListItemModel.fromJson(
              Map<dynamic, dynamic>.from(json),
            ))
        .where((product) => product.productName.isNotEmpty)
        .toList()
        .let(_dedupeProducts);
  }
}

extension _ListLetExtension<T> on List<T> {
  R let<R>(R Function(List<T> value) transform) => transform(this);
}

List<ProductListItemModel> _dedupeProducts(
    List<ProductListItemModel> products) {
  final seen = <String>{};
  final unique = <ProductListItemModel>[];

  for (final product in products) {
    final key =
        '${product.productName.trim().toLowerCase()}|${product.brandName.trim().toLowerCase()}';
    if (seen.add(key)) {
      unique.add(product);
    }
  }

  return unique;
}

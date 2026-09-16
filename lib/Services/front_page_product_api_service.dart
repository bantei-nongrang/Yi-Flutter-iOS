import 'package:dio/dio.dart';
import 'package:yi_app/Models/front_page_product_model.dart';
import 'package:yi_app/Services/auth_api_service.dart';

class FrontPageProductApiService {
  FrontPageProductApiService({Dio? dio}) : _dio = dio ?? Dio();

  static const String frontPageProductsUrl = String.fromEnvironment(
    'LARAVEL_FRONT_PAGE_PRODUCTS_URL',
    defaultValue: '${AuthApiService.apiBaseUrl}/productimage/front-page',
  );
  static const String groceryProductsUrl = String.fromEnvironment(
    'LARAVEL_GROCERY_PRODUCTS_URL',
    defaultValue: '${AuthApiService.apiBaseUrl}/productimage/grocery',
  );
  static const String topPickProductsUrl = String.fromEnvironment(
    'LARAVEL_TOP_PICK_PRODUCTS_URL',
    defaultValue: '${AuthApiService.apiBaseUrl}/productimage/top-pick',
  );
  static const String newArrivalProductsUrl = String.fromEnvironment(
    'LARAVEL_NEW_ARRIVAL_PRODUCTS_URL',
    defaultValue: '${AuthApiService.apiBaseUrl}/productimage/new-arrival',
  );
  static const String specialOfferProductsUrl = String.fromEnvironment(
    'LARAVEL_SPECIAL_OFFER_PRODUCTS_URL',
    defaultValue: '${AuthApiService.apiBaseUrl}/productimage/special-offer',
  );

  final Dio _dio;

  Future<List<FrontPageProductModel>> fetchFrontPageProducts() async {
    return _fetchFeaturedProducts(frontPageProductsUrl);
  }

  Future<List<FrontPageProductModel>> fetchGroceryProducts() async {
    return _fetchFeaturedProducts(groceryProductsUrl);
  }

  Future<List<FrontPageProductModel>> fetchTopPickProducts() async {
    return _fetchFeaturedProducts(topPickProductsUrl);
  }

  Future<List<FrontPageProductModel>> fetchNewArrivalProducts() async {
    return _fetchFeaturedProducts(newArrivalProductsUrl);
  }

  Future<List<FrontPageProductModel>> fetchSpecialOfferProducts() async {
    return _fetchFeaturedProducts(specialOfferProductsUrl);
  }

  Future<List<FrontPageProductModel>> _fetchFeaturedProducts(
    String url,
  ) async {
    final response = await _dio.get(
      url,
      options: Options(
        headers: {
          'Accept': 'application/json',
        },
      ),
    );

    final responseData = response.data;
    final productsData = responseData is Map ? responseData['data'] : null;

    if (productsData is! List) {
      return [];
    }

    final products = productsData
        .whereType<Map>()
        .map((json) => FrontPageProductModel.fromJson(
              Map<dynamic, dynamic>.from(json),
            ))
        .where((product) => product.productName.isNotEmpty)
        .toList();

    return _uniqueByProduct(products);
  }

  List<FrontPageProductModel> _uniqueByProduct(
    List<FrontPageProductModel> products,
  ) {
    final seen = <int>{};
    final unique = <FrontPageProductModel>[];

    for (final product in products) {
      final key = product.productId > 0 ? product.productId : product.id;
      if (!seen.add(key)) continue;
      unique.add(product);
    }

    return unique;
  }
}

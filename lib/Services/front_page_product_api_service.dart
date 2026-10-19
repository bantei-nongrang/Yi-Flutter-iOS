import 'package:dio/dio.dart';
import 'package:yi_app/Models/front_page_product_model.dart';
import 'package:yi_app/Services/auth_api_service.dart';

class FeaturedProductsPage {
  const FeaturedProductsPage({
    required this.products,
    required this.total,
    this.currentPage,
    this.lastPage,
  });

  final List<FrontPageProductModel> products;

  /// The Laravel pagination total. Null means the endpoint did not provide it.
  final int? total;
  final int? currentPage;
  final int? lastPage;
}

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

  Future<FeaturedProductsPage> fetchGroceryProductsPage({
    int page = 1,
    int perPage = 8,
  }) {
    return _fetchFeaturedProductsPage(
      groceryProductsUrl,
      queryParameters: {'page': page, 'per_page': perPage},
    );
  }

  /// Fetches every page when the grocery endpoint exposes Laravel pagination.
  /// If it does not paginate, its single response is already the complete list.
  Future<List<FrontPageProductModel>> fetchAllGroceryProducts() async {
    const perPage = 100;
    final firstPage = await fetchGroceryProductsPage(perPage: perPage);
    final products = <FrontPageProductModel>[...firstPage.products];
    final lastPage = firstPage.lastPage;

    if (lastPage != null && lastPage > 1) {
      for (var page = 2; page <= lastPage; page++) {
        final nextPage = await fetchGroceryProductsPage(
          page: page,
          perPage: perPage,
        );
        products.addAll(nextPage.products);
      }
    }

    return _uniqueByProduct(products);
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
    return (await _fetchFeaturedProductsPage(url)).products;
  }

  Future<FeaturedProductsPage> _fetchFeaturedProductsPage(
    String url, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final response = await _dio.get(
      url,
      queryParameters: queryParameters,
      options: Options(
        headers: {
          'Accept': 'application/json',
        },
      ),
    );

    final responseData = response.data;
    final productsData = responseData is Map ? responseData['data'] : null;

    if (productsData is! List) {
      return const FeaturedProductsPage(products: [], total: null);
    }

    final products = productsData
        .whereType<Map>()
        .map((json) => FrontPageProductModel.fromJson(
              Map<dynamic, dynamic>.from(json),
            ))
        .where((product) => product.productName.isNotEmpty)
        .toList();

    final meta = responseData['meta'];
    final pagination = responseData['pagination'];
    final total = _readInt(
      responseData['total'] ??
          (meta is Map ? meta['total'] : null) ??
          (pagination is Map ? pagination['total'] : null),
    );
    final currentPage = _readInt(
      (meta is Map ? meta['current_page'] : null) ??
          (pagination is Map ? pagination['current_page'] : null),
    );
    final lastPage = _readInt(
      (meta is Map ? meta['last_page'] : null) ??
          (pagination is Map ? pagination['last_page'] : null),
    );

    return FeaturedProductsPage(
      products: _uniqueByProduct(products),
      total: total,
      currentPage: currentPage,
      lastPage: lastPage,
    );
  }

  int? _readInt(dynamic value) => int.tryParse(value?.toString() ?? '');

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

import 'package:dio/dio.dart';
import 'package:yi_app/Models/carousel_model.dart';
import 'package:yi_app/Services/auth_api_service.dart';

class CarouselApiService {
  CarouselApiService({Dio? dio}) : _dio = dio ?? Dio();

  static const String carouselUrl = String.fromEnvironment(
    'LARAVEL_CAROUSEL_URL',
    defaultValue: '${AuthApiService.apiBaseUrl}/carousels',
  );

  final Dio _dio;

  Future<List<CarouselModel>> fetchCarousels() async {
    final response = await _dio.get(
      carouselUrl,
      options: Options(
        headers: {
          'Accept': 'application/json',
        },
      ),
    );

    final responseData = response.data;
    if (responseData is! List) {
      return [];
    }

    return responseData
        .whereType<Map>()
        .map((json) => CarouselModel.fromJson(json))
        .where((carousel) => carousel.imageUrl.isNotEmpty)
        .toList()
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
  }
}

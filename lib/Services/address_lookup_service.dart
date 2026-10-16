import 'package:dio/dio.dart';
import 'package:yi_app/Services/auth_api_service.dart';
import 'package:yi_app/Services/auth_token_storage.dart';

class AddressSuggestion {
  const AddressSuggestion({required this.id, required this.label});
  final String id;
  final String label;
}

class AddressPlace {
  const AddressPlace({
    required this.latitude,
    required this.longitude,
    required this.street,
    required this.locality,
    required this.city,
    required this.district,
    required this.state,
    required this.country,
    required this.pinCode,
  });

  final double latitude;
  final double longitude;
  final String street, locality, city, district, state, country, pinCode;

  factory AddressPlace.fromJson(Map data) {
    final latitude = double.tryParse('${data['latitude']}');
    final longitude = double.tryParse('${data['longitude']}');
    if (latitude == null ||
        longitude == null ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        latitude.abs() > 90 ||
        longitude.abs() > 180) {
      throw const FormatException('This address has no valid map location.');
    }
    String field(String key) => data[key]?.toString().trim() ?? '';
    return AddressPlace(
      latitude: latitude,
      longitude: longitude,
      street: field('street'),
      locality: field('locality'),
      city: field('city'),
      district: field('district'),
      state: field('state'),
      country: field('country'),
      pinCode: field('pin_code'),
    );
  }
}

class DeliveryEligibility {
  const DeliveryEligibility(
      {required this.deliverable, required this.distanceKm});
  static const outsideMessage = "Sorry, we don't deliver to this area yet.";
  final bool deliverable;
  final double distanceKm;

  factory DeliveryEligibility.fromJson(Map data) {
    final distance = double.tryParse('${data['distance_km']}');
    if (data['deliverable'] is! bool ||
        distance == null ||
        !distance.isFinite ||
        distance < 0) {
      throw const FormatException(
          'Delivery availability could not be verified.');
    }
    return DeliveryEligibility(
      deliverable: data['deliverable'] == true && distance <= 15,
      distanceKm: distance,
    );
  }
}

/// Server-side Places proxy: see docs/address-autocomplete-backend.md.
class AddressLookupService {
  // Enable after deploying the Laravel routes and save-time validation.
  static const enabled = bool.fromEnvironment('ADDRESS_LOOKUP_ENABLED');
  AddressLookupService({Dio? dio, Future<String?> Function()? readToken})
      : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 15),
            )),
        _readToken = readToken ?? AuthTokenStorage().readSanctumToken;

  final Dio _dio;
  final Future<String?> Function() _readToken;
  static const baseUrl = '${AuthApiService.apiBaseUrl}/address-lookup';

  Future<Options> _options() async {
    final token = await _readToken();
    if (token == null || token.isEmpty) {
      throw StateError('Please log in again to search addresses.');
    }
    return Options(headers: {
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    });
  }

  Future<List<AddressSuggestion>> search(String query, String sessionToken,
      {CancelToken? cancelToken}) async {
    final response = await _dio.get('$baseUrl/suggestions',
        queryParameters: {'input': query, 'session_token': sessionToken},
        options: await _options(),
        cancelToken: cancelToken);
    final data = response.data;
    if (data is! Map || data['suggestions'] is! List) {
      throw const FormatException('Address search is temporarily unavailable.');
    }
    return (data['suggestions'] as List)
        .whereType<Map>()
        .map((item) => AddressSuggestion(
            id: item['place_id']?.toString() ?? '',
            label: item['description']?.toString() ?? ''))
        .where((item) => item.id.isNotEmpty && item.label.isNotEmpty)
        .toList();
  }

  Future<AddressPlace> details(String id, String sessionToken) async {
    final response = await _dio.get('$baseUrl/place',
        queryParameters: {'place_id': id, 'session_token': sessionToken},
        options: await _options());
    if (response.data is! Map) {
      throw const FormatException('Could not load this address.');
    }
    return AddressPlace.fromJson(response.data as Map);
  }

  Future<DeliveryEligibility> check(double latitude, double longitude) async {
    final response = await _dio.post('$baseUrl/eligibility',
        data: {'latitude': latitude, 'longitude': longitude},
        options: await _options());
    if (response.data is! Map) {
      throw const FormatException(
          'Delivery availability could not be verified.');
    }
    return DeliveryEligibility.fromJson(response.data as Map);
  }

  static String messageFor(Object error) {
    if (error is DioException) {
      final status = error.response?.statusCode;
      if (status == 401) return 'Please log in again to search addresses.';
      if (status == 429) return 'Too many searches. Please try again shortly.';
      return 'Address lookup is unavailable. Please try again shortly.';
    }
    if (error is FormatException) return error.message;
    if (error is StateError) return error.message;
    return 'Could not verify this address. Please try again.';
  }
}

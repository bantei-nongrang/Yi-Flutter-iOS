import 'package:dio/dio.dart';
import 'package:yi_app/Models/user_address.dart';
import 'package:yi_app/Services/auth_api_service.dart';

class AddressApiService {
  AddressApiService({Dio? dio}) : _dio = dio ?? Dio();

  static const String addressesUrl = String.fromEnvironment(
    'LARAVEL_ADDRESSES_URL',
    defaultValue: '${AuthApiService.apiBaseUrl}/addresses',
  );

  final Dio _dio;

  Future<List<UserAddress>> fetchAddresses({
    required String sanctumToken,
  }) async {
    final response = await _dio.get(
      addressesUrl,
      options: _authOptions(sanctumToken),
    );

    final rawAddresses = _extractList(response.data);
    return rawAddresses
        .whereType<Map>()
        .map((address) => UserAddress.fromJson(address))
        .toList();
  }

  Future<UserAddress> createAddress({
    required String sanctumToken,
    required UserAddress address,
  }) async {
    final response = await _dio.post(
      addressesUrl,
      data: address.toJson(),
      options: _authOptions(sanctumToken),
    );

    return UserAddress.fromJson(_extractObject(response.data));
  }

  Future<UserAddress> updateAddress({
    required String sanctumToken,
    required UserAddress address,
  }) async {
    final id = address.id;
    if (id == null) {
      throw ArgumentError('Address id is required for update.');
    }

    final response = await _dio.put(
      '$addressesUrl/$id',
      data: address.toJson(),
      options: _authOptions(sanctumToken),
    );

    return UserAddress.fromJson(_extractObject(response.data));
  }

  Future<void> deleteAddress({
    required String sanctumToken,
    required int addressId,
  }) {
    return _dio.delete(
      '$addressesUrl/$addressId',
      options: _authOptions(sanctumToken),
    );
  }

  Future<UserAddress> changeCartAddress({
    required String sanctumToken,
    required int addressId,
  }) async {
    final response = await _dio.post(
      '${AuthApiService.apiBaseUrl}/cart/update_address/$addressId',
      options: _authOptions(sanctumToken),
    );

    return UserAddress.fromJson(_extractObject(response.data));
  }

  List<dynamic> _extractList(dynamic responseData) {
    if (responseData is List) return responseData;
    if (responseData is Map) {
      final data = responseData['data'];
      if (data is List) return data;

      final addresses = responseData['addresses'];
      if (addresses is List) return addresses;
    }
    return const [];
  }

  Map<dynamic, dynamic> _extractObject(dynamic responseData) {
    if (responseData is Map) {
      final data = responseData['data'];
      if (data is Map) return data;

      final address = responseData['address'];
      if (address is Map) return address;

      return responseData;
    }
    return const {};
  }

  Options _authOptions(String sanctumToken) {
    return Options(
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $sanctumToken',
      },
    );
  }
}

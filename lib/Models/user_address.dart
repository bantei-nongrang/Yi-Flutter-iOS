class UserAddress {
  const UserAddress({
    this.id,
    required this.fullName,
    required this.phoneNumber,
    required this.houseFlatNo,
    required this.addressLine1,
    required this.addressLine2,
    required this.landmark,
    required this.locality,
    this.city = '',
    required this.district,
    required this.state,
    required this.country,
    required this.pinCode,
    this.latitude,
    this.longitude,
    this.isActive,
    this.isPrimary,
  });

  final int? id;
  final String fullName;
  final String phoneNumber;
  final String houseFlatNo;
  final String addressLine1;
  final String addressLine2;
  final String landmark;
  final String locality;
  final String city;
  final String district;
  final String state;
  final String country;
  final String pinCode;
  final double? latitude;
  final double? longitude;
  final bool? isActive;
  final bool? isPrimary;

  factory UserAddress.fromJson(Map<dynamic, dynamic> json) {
    return UserAddress(
      id: _parseInt(
        json['id'] ?? json['address_book_id'] ?? json['addressBookId'],
      ),
      fullName: _readString(json, ['full_name', 'fullName', 'name']),
      phoneNumber: _readString(json, [
        'phone_number',
        'phoneNumber',
        'mobile_number',
        'mobileNumber',
        'phone',
        'mobile',
      ]),
      houseFlatNo: _readString(json, ['house_flat_no', 'houseFlatNo', 'house']),
      addressLine1:
          _readString(json, ['address_line_1', 'addressLine1', 'address1']),
      addressLine2:
          _readString(json, ['address_line_2', 'addressLine2', 'address2']),
      landmark: _readString(json, ['landmark']),
      locality: _readString(json, ['locality']),
      city: _readString(json, ['city']),
      district: _readString(json, ['district']),
      state: _readString(json, ['state']),
      country: _readString(json, ['country']),
      pinCode: _readString(json, ['pin_code', 'pinCode', 'pincode']),
      latitude: _parseDouble(json['latitude']),
      longitude: _parseDouble(json['longitude']),
      isActive: _parseBool(json['is_active'] ?? json['isActive']),
      isPrimary: _parseBool(json['is_primary'] ?? json['isPrimary']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'full_name': fullName,
      'phone_number': phoneNumber,
      'house_flat_no': houseFlatNo,
      'address_line_1': addressLine1,
      'address_line_2': addressLine2,
      'landmark': landmark,
      'locality': locality,
      if (city.isNotEmpty) 'city': city,
      'district': district,
      'state': state,
      'country': country,
      'pin_code': pinCode,
      'latitude': latitude?.toString(),
      'longitude': longitude?.toString(),
      if (isActive != null) 'is_active': isActive,
      if (isPrimary != null) 'is_primary': isPrimary,
    };
  }

  UserAddress copyWith({
    int? id,
    String? fullName,
    String? phoneNumber,
    String? houseFlatNo,
    String? addressLine1,
    String? addressLine2,
    String? landmark,
    String? locality,
    String? city,
    String? district,
    String? state,
    String? country,
    String? pinCode,
    double? latitude,
    double? longitude,
    bool? isActive,
    bool? isPrimary,
  }) {
    return UserAddress(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      houseFlatNo: houseFlatNo ?? this.houseFlatNo,
      addressLine1: addressLine1 ?? this.addressLine1,
      addressLine2: addressLine2 ?? this.addressLine2,
      landmark: landmark ?? this.landmark,
      locality: locality ?? this.locality,
      city: city ?? this.city,
      district: district ?? this.district,
      state: state ?? this.state,
      country: country ?? this.country,
      pinCode: pinCode ?? this.pinCode,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      isActive: isActive ?? this.isActive,
      isPrimary: isPrimary ?? this.isPrimary,
    );
  }

  String get summary {
    return [
      houseFlatNo,
      addressLine1,
      addressLine2,
      locality,
      city,
      district,
      state,
      pinCode,
    ].where((part) => part.trim().isNotEmpty).toSet().join(', ');
  }

  static String _readString(Map<dynamic, dynamic> json, List<String> keys) {
    for (final key in keys) {
      final value = json[key]?.toString().trim();
      if (value != null && value.isNotEmpty) return value;
    }
    return '';
  }

  static int? _parseInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '');
  }

  static double? _parseDouble(dynamic value) {
    if (value is double) return value;
    if (value is int) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }

  static bool? _parseBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    final normalized = value?.toString().trim().toLowerCase();
    if (normalized == 'true' || normalized == '1') return true;
    if (normalized == 'false' || normalized == '0') return false;
    return null;
  }
}

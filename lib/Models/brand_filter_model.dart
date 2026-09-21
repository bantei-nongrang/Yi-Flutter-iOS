import 'package:yi_app/Utils/laravel_image_url.dart';

class BrandFilterModel {
  const BrandFilterModel({
    required this.id,
    required this.subCategoryId,
    required this.brandName,
    required this.slug,
    required this.isActive,
    this.logoUrl,
  });

  final int id;
  final int subCategoryId;
  final String brandName;
  final String slug;
  final bool isActive;
  final String? logoUrl;

  factory BrandFilterModel.fromJson(Map<dynamic, dynamic> json) {
    return BrandFilterModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      subCategoryId:
          int.tryParse(json['sub_category_id']?.toString() ?? '') ?? 0,
      brandName: json['brand_name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      isActive: _readBool(json['is_active']),
      logoUrl: resolveLaravelImageUrl(json['logo']),
    );
  }
}

bool _readBool(dynamic value) {
  if (value is bool) return value;
  final normalized = value?.toString().trim().toLowerCase();
  return normalized == '1' || normalized == 'true' || normalized == 'yes';
}

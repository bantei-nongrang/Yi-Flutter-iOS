import 'package:yi_app/Utils/laravel_image_url.dart';

class SubCategoryModel {
  const SubCategoryModel({
    required this.id,
    required this.subcategoryName,
    required this.slug,
    this.imageUrl,
  });

  final int id;
  final String subcategoryName;
  final String slug;
  final String? imageUrl;

  factory SubCategoryModel.fromJson(Map<dynamic, dynamic> json) {
    return SubCategoryModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      subcategoryName: json['subcategory_name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      imageUrl: resolveLaravelImageUrl(json['image_url'] ?? json['image']),
    );
  }
}

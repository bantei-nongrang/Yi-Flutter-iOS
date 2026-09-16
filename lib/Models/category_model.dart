import 'package:yi_app/Utils/laravel_image_url.dart';

class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.categoryName,
    required this.slug,
    this.imageUrl,
  });

  final int id;
  final String categoryName;
  final String slug;
  final String? imageUrl;

  factory CategoryModel.fromJson(Map<dynamic, dynamic> json) {
    return CategoryModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      categoryName: json['category_name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      imageUrl: resolveLaravelImageUrl(json['image_url'] ?? json['image']),
    );
  }
}

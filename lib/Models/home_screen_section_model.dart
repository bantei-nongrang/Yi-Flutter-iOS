import 'package:yi_app/Utils/laravel_image_url.dart';

class HomeScreenSectionModel {
  const HomeScreenSectionModel({
    required this.id,
    required this.heading,
    required this.subcategories,
  });

  final int id;
  final String heading;
  final List<HomeScreenSubcategoryModel> subcategories;

  factory HomeScreenSectionModel.fromJson(Map<dynamic, dynamic> json) {
    final subcategoriesData = json['subcategories'];

    return HomeScreenSectionModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      heading: json['heading']?.toString() ?? '',
      subcategories: subcategoriesData is List
          ? subcategoriesData
              .whereType<Map>()
              .map((item) => HomeScreenSubcategoryModel.fromJson(
                    Map<dynamic, dynamic>.from(item),
                  ))
              .where((item) => item.name.isNotEmpty)
              .toList()
          : const [],
    );
  }
}

class HomeScreenSubcategoryModel {
  const HomeScreenSubcategoryModel({
    required this.id,
    required this.name,
    required this.displayOrder,
    this.imageUrl,
  });

  final int id;
  final String name;
  final int displayOrder;
  final String? imageUrl;

  factory HomeScreenSubcategoryModel.fromJson(Map<dynamic, dynamic> json) {
    return HomeScreenSubcategoryModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name: json['name']?.toString() ?? '',
      displayOrder: int.tryParse(json['display_order']?.toString() ?? '') ?? 0,
      imageUrl: resolveLaravelImageUrl(json['image_url'] ?? json['image']),
    );
  }
}

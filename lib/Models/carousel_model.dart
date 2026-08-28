class CarouselModel {
  const CarouselModel({
    required this.id,
    required this.title,
    required this.categoryId,
    required this.imageUrl,
    required this.displayOrder,
  });

  final int id;
  final String title;
  final int categoryId;
  final String imageUrl;
  final int displayOrder;

  factory CarouselModel.fromJson(Map<dynamic, dynamic> json) {
    return CarouselModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      title: json['category']?.toString() ?? json['title']?.toString() ?? '',
      categoryId: int.tryParse(json['category_id']?.toString() ?? '') ?? 0,
      imageUrl: json['image']?.toString() ?? '',
      displayOrder: int.tryParse(json['display_order']?.toString() ?? '') ?? 0,
    );
  }
}

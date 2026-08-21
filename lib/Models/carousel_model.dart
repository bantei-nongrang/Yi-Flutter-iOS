class CarouselModel {
  const CarouselModel({
    required this.id,
    required this.title,
    required this.imageUrl,
    required this.displayOrder,
  });

  final int id;
  final String title;
  final String imageUrl;
  final int displayOrder;

  factory CarouselModel.fromJson(Map<dynamic, dynamic> json) {
    return CarouselModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      title: json['title']?.toString() ?? '',
      imageUrl: json['image']?.toString() ?? '',
      displayOrder: int.tryParse(json['display_order']?.toString() ?? '') ?? 0,
    );
  }
}

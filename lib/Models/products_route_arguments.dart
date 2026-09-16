class ProductsRouteArguments {
  const ProductsRouteArguments({
    required this.categoryId,
    required this.categoryName,
    this.initialSubCategoryId,
  });

  final int categoryId;
  final String categoryName;
  final int? initialSubCategoryId;
}

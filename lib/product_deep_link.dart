/// Parses the HTTPS product URLs returned by the Laravel API.
///
/// Supported public URL shapes are `/product/{id}` and `/products/{id}`.
/// Query-string IDs are also accepted for backwards-compatible shared URLs.
int? productIdFromUri(Uri uri) {
  final isHttpsProductLink = (uri.scheme == 'https' || uri.scheme == 'http') &&
      (uri.host == 'yiadmin.com' || uri.host == 'www.yiadmin.com');
  final isLegacyProductLink = uri.scheme == 'yi' && uri.host == 'product';
  final isInternalProductRoute = uri.scheme.isEmpty;

  if (!isHttpsProductLink && !isLegacyProductLink && !isInternalProductRoute) {
    return null;
  }

  final segments = uri.pathSegments;
  if (segments.length >= 2 &&
      (segments.first == 'product' || segments.first == 'products')) {
    final pathId = int.tryParse(segments[1]);
    if (pathId != null && pathId > 0) return pathId;
  }

  final isLegacyDetailPath =
      uri.path == '/detail' || uri.path == '/product/detail';
  if (!isLegacyDetailPath) return null;

  final rawProductId = uri.queryParameters['productId'] ??
      uri.queryParameters['product_id'] ??
      uri.queryParameters['id'];
  final productId = int.tryParse(rawProductId ?? '');
  return productId != null && productId > 0 ? productId : null;
}

String? productRouteFromUri(Uri uri) {
  return productIdFromUri(uri) == null ? null : uri.toString();
}

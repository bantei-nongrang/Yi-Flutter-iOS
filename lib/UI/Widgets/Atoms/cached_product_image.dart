import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

/// Product image with memory + disk caching and a consistent loading state.
class CachedProductImage extends StatelessWidget {
  const CachedProductImage({
    super.key,
    required this.imageUrl,
    required this.fit,
    this.width,
    this.height,
    this.memCacheWidth,
    this.memCacheHeight,
    this.placeholder,
    this.errorWidget,
  });

  final String imageUrl;
  final BoxFit fit;
  final double? width;
  final double? height;
  final int? memCacheWidth;
  final int? memCacheHeight;
  final Widget? placeholder;
  final Widget? errorWidget;

  @override
  Widget build(BuildContext context) {
    return CachedNetworkImage(
      imageUrl: imageUrl,
      width: width,
      height: height,
      memCacheWidth: memCacheWidth,
      memCacheHeight: memCacheHeight,
      fit: fit,
      fadeInDuration: Duration.zero,
      useOldImageOnUrlChange: true,
      placeholder: (_, __) => placeholder ??
          const ColoredBox(color: Color(0xffF3F5F7)),
      errorWidget: (_, __, ___) => errorWidget ??
          const Center(
            child: Icon(
              Icons.image_not_supported_outlined,
              color: Colors.grey,
            ),
          ),
    );
  }
}

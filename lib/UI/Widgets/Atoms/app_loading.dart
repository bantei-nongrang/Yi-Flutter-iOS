import 'package:material_ui/material_ui.dart';
import 'package:yi_app/product_image_constants.dart';

class AppLoading extends StatefulWidget {
  const AppLoading({super.key, required this.child});

  final Widget child;

  @override
  State<AppLoading> createState() => _AppLoadingState();
}

class _AppLoadingState extends State<AppLoading>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            final width = bounds.width;
            final shimmerPosition = (_controller.value * 2) - 1;

            return LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: const [
                Color(0xffEEF2F6),
                Color(0xffF8FAFC),
                Color(0xffEEF2F6),
              ],
              stops: const [0.20, 0.50, 0.80],
              transform: _SlidingGradientTransform(
                slidePercent: shimmerPosition,
                width: width,
              ),
            ).createShader(bounds);
          },
          child: child,
        );
      },
    );
  }
}

class AppLoadingBox extends StatelessWidget {
  const AppLoadingBox({
    super.key,
    this.width,
    this.height,
    this.radius = 8,
    this.margin,
  });

  final double? width;
  final double? height;
  final double radius;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    return AppLoading(
      child: Container(
        width: width,
        height: height,
        margin: margin,
        decoration: BoxDecoration(
          color: const Color(0xffE9EEF4),
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

class AppInlineLoader extends StatelessWidget {
  const AppInlineLoader({
    super.key,
    this.size = 20,
    this.color = Colors.black,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: AppLoadingBox(
        width: size,
        height: size,
        radius: size / 2,
      ),
    );
  }
}

class ProductGridLoading extends StatelessWidget {
  const ProductGridLoading({
    super.key,
    this.itemCount = 6,
    this.padding = const EdgeInsets.fromLTRB(8, 8, 8, 24),
  });

  final int itemCount;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final cardWidth = (width - 24) / 2;
        final imageHeight = cardWidth / 1.05;

        return GridView.builder(
          padding: padding,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            mainAxisExtent: imageHeight + 78,
          ),
          itemCount: itemCount,
          itemBuilder: (context, index) => const _ProductLoadingCard(),
        );
      },
    );
  }
}

class SliverProductGridLoading extends StatelessWidget {
  const SliverProductGridLoading({
    super.key,
    this.itemCount = 6,
    this.padding = const EdgeInsets.fromLTRB(8, 8, 8, 24),
  });

  final int itemCount;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: ProductGridLoading(
        itemCount: itemCount,
        padding: padding,
      ),
    );
  }
}

class HorizontalProductLoading extends StatelessWidget {
  const HorizontalProductLoading({
    super.key,
    this.itemCount = 5,
    this.height = kFrontPageCardHeight,
  });

  final int itemCount;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        scrollDirection: Axis.horizontal,
        itemCount: itemCount,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          return const SizedBox(
            width: kFrontPageCardWidth,
            child: _ProductLoadingCard(),
          );
        },
      ),
    );
  }
}

class CategoryLoadingGrid extends StatelessWidget {
  const CategoryLoadingGrid({super.key, this.itemCount = 8});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.65,
      ),
      itemCount: itemCount,
      itemBuilder: (context, index) => const Column(
        children: [
          AppLoadingBox(width: 68, height: 68, radius: 10),
          SizedBox(height: 8),
          AppLoadingBox(width: 58, height: 10, radius: 5),
          SizedBox(height: 5),
          AppLoadingBox(width: 42, height: 10, radius: 5),
        ],
      ),
    );
  }
}

class AppBannerLoading extends StatelessWidget {
  const AppBannerLoading({super.key, this.height = 204});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: AppLoadingBox(
        width: double.infinity,
        height: height,
        radius: 10,
      ),
    );
  }
}

class AppListLoading extends StatelessWidget {
  const AppListLoading({
    super.key,
    this.itemCount = 4,
    this.showImage = true,
    this.padding = const EdgeInsets.all(10),
  });

  final int itemCount;
  final bool showImage;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: padding,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: itemCount,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              if (showImage) ...[
                const AppLoadingBox(width: 64, height: 64, radius: 8),
                const SizedBox(width: 12),
              ],
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppLoadingBox(width: double.infinity, height: 14),
                    SizedBox(height: 10),
                    AppLoadingBox(width: 190, height: 12),
                    SizedBox(height: 10),
                    AppLoadingBox(width: 110, height: 12),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class CartSummaryLoading extends StatelessWidget {
  const CartSummaryLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        AppListLoading(itemCount: 3, padding: EdgeInsets.zero),
        SizedBox(height: 10),
        _PriceBlockLoading(),
      ],
    );
  }
}

class AddressLoadingList extends StatelessWidget {
  const AddressLoadingList({super.key, this.itemCount = 3});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return AppListLoading(
      itemCount: itemCount,
      showImage: false,
      padding: EdgeInsets.zero,
    );
  }
}

class ProductDetailLoading extends StatelessWidget {
  const ProductDetailLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        AppLoadingBox(width: double.infinity, height: 320, radius: 10),
        SizedBox(height: 18),
        AppLoadingBox(width: 220, height: 20),
        SizedBox(height: 12),
        AppLoadingBox(width: 140, height: 16),
        SizedBox(height: 18),
        AppLoadingBox(width: double.infinity, height: 46, radius: 6),
        SizedBox(height: 24),
        AppLoadingBox(width: double.infinity, height: 12),
        SizedBox(height: 10),
        AppLoadingBox(width: double.infinity, height: 12),
        SizedBox(height: 10),
        AppLoadingBox(width: 210, height: 12),
      ],
    );
  }
}

class SearchSuggestionLoading extends StatelessWidget {
  const SearchSuggestionLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xffE6E8EE)),
        ),
        child: const Column(
          children: [
            AppLoadingBox(width: double.infinity, height: 14),
            SizedBox(height: 14),
            AppLoadingBox(width: double.infinity, height: 14),
            SizedBox(height: 14),
            AppLoadingBox(width: double.infinity, height: 14),
          ],
        ),
      ),
    );
  }
}

class _ProductLoadingCard extends StatelessWidget {
  const _ProductLoadingCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SizedBox(
              width: double.infinity,
              child: AppLoadingBox(
                width: double.infinity,
                radius: 10,
              ),
            ),
          ),
          SizedBox(height: 8),
          AppLoadingBox(width: double.infinity, height: 12),
          SizedBox(height: 7),
          AppLoadingBox(width: 88, height: 12),
          SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: AppLoadingBox(
              width: 58,
              height: 28,
              radius: 6,
            ),
          ),
        ],
      ),
    );
  }
}

class _PriceBlockLoading extends StatelessWidget {
  const _PriceBlockLoading();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Column(
        children: [
          AppLoadingBox(width: double.infinity, height: 14),
          SizedBox(height: 12),
          AppLoadingBox(width: double.infinity, height: 14),
          SizedBox(height: 12),
          AppLoadingBox(width: double.infinity, height: 14),
        ],
      ),
    );
  }
}

class _SlidingGradientTransform extends GradientTransform {
  const _SlidingGradientTransform({
    required this.slidePercent,
    required this.width,
  });

  final double slidePercent;
  final double width;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(width * slidePercent, 0, 0);
  }
}

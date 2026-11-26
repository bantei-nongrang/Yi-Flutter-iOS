import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:yi_app/Models/carousel_model.dart';
import 'package:yi_app/Models/products_route_arguments.dart';
import 'package:yi_app/Services/carousel_api_service.dart';
import 'package:yi_app/UI/Widgets/Atoms/app_loading.dart';

class HomeScreenCarousel extends StatefulWidget {
  const HomeScreenCarousel({super.key});

  @override
  State<HomeScreenCarousel> createState() => _HomeScreenCarouselState();
}

class _HomeScreenCarouselState extends State<HomeScreenCarousel> {
  static const _bannerAspectRatio = 16 / 8.8;
  static const _bannerRadius = 18.0;
  final CarouselApiService _carouselApiService = CarouselApiService();
  late final Future<List<CarouselModel>> _carouselsFuture;
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _autoScrollInitialized = false;

  @override
  void initState() {
    super.initState();
    _carouselsFuture = _carouselApiService.fetchCarousels();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _startAutoScroll(int itemCount) {
    if (_autoScrollInitialized || itemCount <= 1) return;
    _autoScrollInitialized = true;

    Future.doWhile(() async {
      await Future.delayed(const Duration(seconds: 4));
      if (!mounted) return false;

      final nextPage = (_currentPage + 1) % itemCount;
      await _pageController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeInOut,
      );
      return mounted;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bannerHeight =
        (MediaQuery.sizeOf(context).width - 32) / _bannerAspectRatio;

    return SliverToBoxAdapter(
      child: SizedBox(
        height: bannerHeight + 26,
        child: FutureBuilder<List<CarouselModel>>(
          future: _carouselsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const AppBannerLoading();
            }

            final carousels = snapshot.data ?? const <CarouselModel>[];
            if (carousels.isEmpty) {
              return const Center(
                child: Text('No carousel images available'),
              );
            }

            _startAutoScroll(carousels.length);

            return Column(
              children: [
                SizedBox(
                  height: bannerHeight,
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: carousels.length,
                    onPageChanged: (index) {
                      setState(() => _currentPage = index);
                    },
                    itemBuilder: (BuildContext context, int index) {
                      final carousel = carousels[index];

                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(_bannerRadius),
                            border: Border.all(
                              color: const Color(0xffEEEEEE),
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x12000000),
                                blurRadius: 14,
                                offset: Offset(0, 5),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(_bannerRadius),
                            child: Material(
                              color: const Color(0xffF7F8FA),
                              child: InkWell(
                                onTap: carousel.categoryId <= 0
                                    ? null
                                    : () {
                                        Navigator.of(context).pushNamed(
                                          '/products',
                                          arguments: ProductsRouteArguments(
                                            categoryId: carousel.categoryId,
                                            categoryName: carousel.title,
                                          ),
                                        );
                                      },
                                child: Image.network(
                                  carousel.imageUrl,
                                  fit: BoxFit.contain,
                                  width: double.infinity,
                                  height: double.infinity,
                                  errorBuilder: (context, error, stackTrace) {
                                    return const Center(
                                      child: Icon(
                                        Icons.image_not_supported_outlined,
                                        size: 42,
                                        color: Colors.grey,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    carousels.length,
                    (index) => AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                      width: index == _currentPage ? 16 : 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: index == _currentPage
                            ? const Color(0xff1B5E20)
                            : const Color(0xffD6D6D6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

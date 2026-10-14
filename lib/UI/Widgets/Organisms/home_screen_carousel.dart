import 'dart:async';

import 'package:flutter/material.dart';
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
    return SliverToBoxAdapter(
      child: SizedBox(
        height: 220,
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

            return PageView.builder(
              controller: _pageController,
              itemCount: carousels.length,
              onPageChanged: (index) {
                _currentPage = index;
              },
              itemBuilder: (BuildContext context, int index) {
                final carousel = carousels[index];

                return Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Material(
                    color: const Color(0xffEEF5FF),
                    borderRadius: BorderRadius.circular(10.0),
                    clipBehavior: Clip.antiAlias,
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
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.network(
                            carousel.imageUrl,
                            fit: BoxFit.cover,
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
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

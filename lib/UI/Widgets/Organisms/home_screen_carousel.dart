import 'package:flutter/material.dart';
import 'package:yi_app/Models/carousel_model.dart';
import 'package:yi_app/Services/carousel_api_service.dart';

class HomeScreenCarousel extends StatefulWidget {
  const HomeScreenCarousel({super.key});

  @override
  State<HomeScreenCarousel> createState() => _HomeScreenCarouselState();
}

class _HomeScreenCarouselState extends State<HomeScreenCarousel> {
  final CarouselApiService _carouselApiService = CarouselApiService();
  late final Future<List<CarouselModel>> _carouselsFuture;

  @override
  void initState() {
    super.initState();
    _carouselsFuture = _carouselApiService.fetchCarousels();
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
              return const Center(child: CircularProgressIndicator());
            }

            final carousels = snapshot.data ?? const <CarouselModel>[];
            if (carousels.isEmpty) {
              return const Center(
                child: Text('No carousel images available'),
              );
            }

            return PageView.builder(
              itemCount: carousels.length,
              itemBuilder: (BuildContext context, int index) {
                final carousel = carousels[index];

                return Container(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  height: 200,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10.0),
                    color: const Color(0xffEEF5FF),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10.0),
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
                );
              },
            );
          },
        ),
      ),
    );
  }
}

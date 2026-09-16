import 'package:flutter/material.dart';
import 'package:yi_app/Models/home_screen_section_model.dart';
import 'package:yi_app/Models/products_route_arguments.dart';
import 'package:yi_app/Services/home_screen_section_api_service.dart';

class HomeScreenSections extends StatefulWidget {
  const HomeScreenSections({super.key});

  @override
  State<HomeScreenSections> createState() => _HomeScreenSectionsState();
}

class _HomeScreenSectionsState extends State<HomeScreenSections> {
  final HomeScreenSectionApiService _apiService = HomeScreenSectionApiService();
  late Future<List<HomeScreenSectionModel>> _sectionsFuture;

  @override
  void initState() {
    super.initState();
    _sectionsFuture = _apiService.fetchSections();
  }

  void _retry() {
    setState(() {
      _sectionsFuture = _apiService.fetchSections();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<HomeScreenSectionModel>>(
      future: _sectionsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }

        if (snapshot.hasError) {
          debugPrint('Home screen sections fetch failed: ${snapshot.error}');
          return SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              child: Column(
                children: [
                  const Text('Failed to load sections'),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _retry,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }

        final sections = snapshot.data ?? [];
        if (sections.isEmpty) {
          return const SliverToBoxAdapter(child: SizedBox.shrink());
        }

        return SliverList.builder(
          itemCount: sections.length,
          itemBuilder: (context, index) {
            return _HomeScreenSection(section: sections[index]);
          },
        );
      },
    );
  }
}

class _HomeScreenSection extends StatelessWidget {
  const _HomeScreenSection({required this.section});

  final HomeScreenSectionModel section;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              section.heading,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 25,
              ),
            ),
          ),
          SizedBox(
            height: 132,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: section.subcategories.length,
              separatorBuilder: (context, index) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                return _HomeScreenSubcategoryCard(
                  section: section,
                  subcategory: section.subcategories[index],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeScreenSubcategoryCard extends StatelessWidget {
  const _HomeScreenSubcategoryCard({
    required this.section,
    required this.subcategory,
  });

  final HomeScreenSectionModel section;
  final HomeScreenSubcategoryModel subcategory;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () {
        Navigator.of(context).pushNamed(
          '/products',
          arguments: ProductsRouteArguments(
            categoryId: 0,
            categoryName: section.heading,
            initialSubCategoryId: subcategory.id,
          ),
        );
      },
      child: SizedBox(
        width: 96,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 88,
              decoration: BoxDecoration(
                color: const Color(0xffEEF5FF),
                borderRadius: BorderRadius.circular(8),
              ),
              clipBehavior: Clip.antiAlias,
              child: _SubcategoryImage(imageUrl: subcategory.imageUrl),
            ),
            const SizedBox(height: 6),
            Text(
              subcategory.name,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubcategoryImage extends StatelessWidget {
  const _SubcategoryImage({required this.imageUrl});

  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    if (url == null || url.isEmpty) {
      return const Center(
        child: Icon(
          Icons.category_outlined,
          color: Colors.grey,
          size: 34,
        ),
      );
    }

    return Image.network(
      url,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return const Center(
          child: Icon(
            Icons.category_outlined,
            color: Colors.grey,
            size: 34,
          ),
        );
      },
    );
  }
}

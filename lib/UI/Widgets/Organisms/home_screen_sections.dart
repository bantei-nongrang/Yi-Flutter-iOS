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

class _HomeScreenSection extends StatefulWidget {
  const _HomeScreenSection({required this.section});

  final HomeScreenSectionModel section;

  @override
  State<_HomeScreenSection> createState() => _HomeScreenSectionState();
}

class _HomeScreenSectionState extends State<_HomeScreenSection> {
  static const int _initialSubcategoryCount = 8;
  static const int _itemsPerRow = 4;
  static const double _horizontalPadding = 8;
  static const double _itemSpacing = 8;

  bool _showAllSubcategories = false;

  void _showAll() {
    setState(() {
      _showAllSubcategories = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final subcategories = widget.section.subcategories;
    final hasMoreSubcategories = subcategories.length > _initialSubcategoryCount;
    final visibleSubcategories = _showAllSubcategories || !hasMoreSubcategories
        ? subcategories
        : subcategories.take(_initialSubcategoryCount).toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              widget.section.heading,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 25,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: _horizontalPadding,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final totalSpacing = _itemSpacing * (_itemsPerRow - 1);
                final itemWidth =
                    (constraints.maxWidth - totalSpacing) / _itemsPerRow;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: _itemSpacing,
                      runSpacing: _itemSpacing,
                      children: [
                        for (final subcategory in visibleSubcategories)
                          _HomeScreenSubcategoryCard(
                            section: widget.section,
                            subcategory: subcategory,
                            width: itemWidth,
                          ),
                      ],
                    ),
                    if (hasMoreSubcategories && !_showAllSubcategories) ...[
                      const SizedBox(height: 10),
                      _ViewAllSubcategoriesButton(
                        remainingCount:
                            subcategories.length - _initialSubcategoryCount,
                        onTap: _showAll,
                      ),
                    ],
                  ],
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
    required this.width,
  });

  final HomeScreenSectionModel section;
  final HomeScreenSubcategoryModel subcategory;
  final double width;

  @override
  Widget build(BuildContext context) {
    final imageHeight = (width * 0.9).clamp(64.0, 88.0).toDouble();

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
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: imageHeight,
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

class _ViewAllSubcategoriesButton extends StatelessWidget {
  const _ViewAllSubcategoriesButton({
    required this.remainingCount,
    required this.onTap,
  });

  final int remainingCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          color: const Color(0xffEEF5FF),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xffD9E8FF)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.grid_view_rounded,
              color: Color(0xff2F6FDB),
              size: 18,
            ),
            const SizedBox(width: 8),
            Text(
              'View All',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: const Color(0xff2F6FDB),
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(width: 6),
            Text(
              '+$remainingCount',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Colors.black54,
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

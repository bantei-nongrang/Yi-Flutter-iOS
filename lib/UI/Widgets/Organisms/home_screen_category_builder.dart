import 'package:flutter/material.dart';
import 'package:yi_app/Models/category_model.dart';
import 'package:yi_app/Services/category_api_service.dart';
import 'package:yi_app/UI/Widgets/Atoms/category_widget.dart';

class HomeScreenCateogoryWidget extends StatefulWidget {
  const HomeScreenCateogoryWidget({
    super.key,
    this.maxItems,
    this.onSeeAll,
    this.showHeader = false,
  });

  /// Limits the displayed categories (eight items equals two rows of four).
  final int? maxItems;
  final VoidCallback? onSeeAll;
  final bool showHeader;

  @override
  State<HomeScreenCateogoryWidget> createState() =>
      _HomeScreenCateogoryWidgetState();
}

class _HomeScreenCateogoryWidgetState extends State<HomeScreenCateogoryWidget> {
  final CategoryApiService _categoryApiService = CategoryApiService();
  late Future<List<CategoryModel>> _categoriesFuture;

  @override
  void initState() {
    super.initState();
    _categoriesFuture = _categoryApiService.fetchCategories();
  }

  void _retry() {
    setState(() {
      _categoriesFuture = _categoryApiService.fetchCategories();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<CategoryModel>>(
      future: _categoriesFuture,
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
          debugPrint('Categories fetch failed: ${snapshot.error}');
          return SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              child: Column(
                children: [
                  const Text('Failed to load categories'),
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

        final categories = snapshot.data ?? [];
        if (categories.isEmpty) {
          return const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: Text('No categories found')),
            ),
          );
        }

        final maxItems = widget.maxItems;
        final visibleCategories = maxItems == null
            ? categories
            : categories.take(maxItems).toList();
        final hasMoreCategories =
            maxItems != null && categories.length > maxItems;

        final grid = SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 8.0,
              crossAxisSpacing: 8.0,
              childAspectRatio: 0.65,
            ),
            delegate: SliverChildBuilderDelegate(
              (BuildContext context, int index) =>
                  CategoryWidget(category: visibleCategories[index]),
              childCount: visibleCategories.length,
            ),
          ),
        );

        if (!widget.showHeader) return grid;

        return SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: Row(
                  children: [
                    const Text(
                      'Categories',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 25,
                      ),
                    ),
                    const Spacer(),
                    if (hasMoreCategories)
                      TextButton(
                        onPressed: widget.onSeeAll,
                        child: const Text('See all'),
                      ),
                  ],
                ),
              ),
            ),
            grid,
          ],
        );
      },
    );
  }
}

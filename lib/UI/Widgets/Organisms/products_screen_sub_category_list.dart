import 'package:flutter/material.dart';
import 'package:yi_app/Models/sub_category_model.dart';
import 'package:yi_app/Services/sub_category_api_service.dart';

import '../../../app_colors.dart';
import '../Atoms/app_loading.dart';

class SubCategoryList extends StatefulWidget {
  const SubCategoryList({
    super.key,
    required this.categoryId,
    required this.onSubCategorySelected,
  });

  final int categoryId;
  final ValueChanged<SubCategoryModel> onSubCategorySelected;

  @override
  State<SubCategoryList> createState() => _SubCategoryListState();
}

class _SubCategoryListState extends State<SubCategoryList> {
  final SubCategoryApiService _subCategoryApiService = SubCategoryApiService();
  late Future<List<SubCategoryModel>> _subCategoriesFuture;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _subCategoriesFuture =
        _subCategoryApiService.fetchSubCategories(widget.categoryId);
  }

  @override
  void didUpdateWidget(covariant SubCategoryList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.categoryId != widget.categoryId) {
      _selectedIndex = 0;
      _subCategoriesFuture =
          _subCategoryApiService.fetchSubCategories(widget.categoryId);
    }
  }

  void _retry() {
    setState(() {
      _subCategoriesFuture =
          _subCategoryApiService.fetchSubCategories(widget.categoryId);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.categoryId <= 0) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(8),
          child: Text(
            'No subcategories found',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return FutureBuilder<List<SubCategoryModel>>(
      future: _subCategoriesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Column(
              children: [
                AppLoadingBox(width: 40, height: 40, radius: 20),
                SizedBox(height: 12),
                AppLoadingBox(width: 54, height: 10, radius: 5),
                SizedBox(height: 20),
                AppLoadingBox(width: 40, height: 40, radius: 20),
                SizedBox(height: 12),
                AppLoadingBox(width: 54, height: 10, radius: 5),
                SizedBox(height: 20),
                AppLoadingBox(width: 40, height: 40, radius: 20),
                SizedBox(height: 12),
                AppLoadingBox(width: 54, height: 10, radius: 5),
              ],
            ),
          );
        }

        if (snapshot.hasError) {
          debugPrint('Subcategories fetch failed: ${snapshot.error}');
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Failed to load',
                    textAlign: TextAlign.center,
                  ),
                  TextButton(
                    onPressed: _retry,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }

        final subCategories = snapshot.data ?? [];
        if (subCategories.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                'No subcategories',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        if (_selectedIndex < subCategories.length) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            widget.onSubCategorySelected(subCategories[_selectedIndex]);
          });
        }

        return ListView.builder(
          shrinkWrap: true,
          physics: const BouncingScrollPhysics(),
          itemBuilder: (BuildContext context, int index) {
            if (index == subCategories.length) {
              return const SizedBox(height: 50);
            }

            final subCategory = subCategories[index];
            final isSelected = index == _selectedIndex;

            return InkWell(
              onTap: () {
                setState(() {
                  _selectedIndex = index;
                });
                widget.onSubCategorySelected(subCategory);
              },
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  border: isSelected
                      ? const Border(
                          right: BorderSide(
                            color: AppColors.primaryGreenColor,
                            width: 3,
                          ),
                        )
                      : null,
                ),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: AppColors.greyWhiteColor,
                      child: _SubCategoryImage(imageUrl: subCategory.imageUrl),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        subCategory.subcategoryName,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
          itemCount: subCategories.length + 1,
        );
      },
    );
  }
}

class _SubCategoryImage extends StatelessWidget {
  const _SubCategoryImage({required this.imageUrl});

  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    if (url == null || url.isEmpty) {
      return const Icon(
        Icons.category_outlined,
        color: Colors.grey,
        size: 22,
      );
    }

    return ClipOval(
      child: Image.network(
        url,
        height: 40,
        width: 40,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return const Icon(
            Icons.category_outlined,
            color: Colors.grey,
            size: 22,
          );
        },
      ),
    );
  }
}

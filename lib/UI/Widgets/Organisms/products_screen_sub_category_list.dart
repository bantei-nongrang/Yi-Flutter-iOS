import 'package:material_ui/material_ui.dart';
import 'package:yi_app/Models/sub_category_model.dart';

import '../../../app_colors.dart';
import '../Atoms/app_loading.dart';

class SubCategoryList extends StatelessWidget {
  const SubCategoryList({
    super.key,
    required this.categoryId,
    required this.onSubCategorySelected,
    required this.subCategoriesFuture,
    required this.onRetry,
    this.selectedSubCategoryId,
  });

  final int categoryId;
  final ValueChanged<SubCategoryModel> onSubCategorySelected;

  final Future<List<SubCategoryModel>>? subCategoriesFuture;
  final VoidCallback onRetry;
  final int? selectedSubCategoryId;

  @override
  Widget build(BuildContext context) {
    if (categoryId <= 0) {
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
      future: subCategoriesFuture,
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
                    onPressed: onRetry,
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

        return ListView.builder(
          shrinkWrap: true,
          physics: const BouncingScrollPhysics(),
          itemBuilder: (BuildContext context, int index) {
            if (index == subCategories.length) {
              return const SizedBox(height: 50);
            }

            final subCategory = subCategories[index];
            final isSelected = subCategory.id == selectedSubCategoryId;

            return InkWell(
              onTap: () => onSubCategorySelected(subCategory),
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

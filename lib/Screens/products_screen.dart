import 'package:material_ui/material_ui.dart';

import 'package:yi_app/app_colors.dart';
import 'package:yi_app/Models/sub_category_model.dart';
import 'package:yi_app/Services/sub_category_api_service.dart';
import '../UI/Widgets/Organisms/bottom_cart_container.dart';
import '../UI/Widgets/Organisms/products_screen_grid.dart';
import '../UI/Widgets/Organisms/products_screen_sub_category_list.dart';
import '../UI/Widgets/Atoms/scroll_to_top_button.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({
    super.key,
    required this.categoryId,
    required this.categoryName,
    this.initialSubCategoryId,
  });

  final int categoryId;
  final String categoryName;
  final int? initialSubCategoryId;

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  int? _selectedSubCategoryId;
  int _subCategoryRequestId = 0;
  Future<List<SubCategoryModel>>? _subCategoriesFuture;
  final SubCategoryApiService _subCategoryApiService = SubCategoryApiService();
  final ScrollController _productsScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _selectedSubCategoryId = widget.initialSubCategoryId;
    _loadSubCategories();
  }

  void _loadSubCategories() {
    final categoryId = widget.categoryId;
    final requestId = ++_subCategoryRequestId;
    _subCategoriesFuture = categoryId > 0
        ? _subCategoryApiService.fetchSubCategories(categoryId).then((items) {
            if (mounted && requestId == _subCategoryRequestId) {
              setState(() {
                // Preserve explicit navigation to a valid subcategory.
                if (!items.any((item) => item.id == _selectedSubCategoryId)) {
                  _selectedSubCategoryId =
                      items.isEmpty ? null : items.first.id;
                }
              });
            }
            return items;
          })
        : null;
  }

  @override
  void didUpdateWidget(covariant ProductsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.categoryId != widget.categoryId) {
      _selectedSubCategoryId = widget.initialSubCategoryId;
      _loadSubCategories();
    }
  }

  void _selectSubCategory(int subCategoryId) {
    if (_selectedSubCategoryId == subCategoryId) return;
    setState(() {
      _selectedSubCategoryId = subCategoryId;
    });
  }

  @override
  void dispose() {
    _productsScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showSubCategoryList = widget.categoryId > 0;

    return Scaffold(
      backgroundColor: AppColors.greyWhiteColor,
      appBar: AppBar(
        leadingWidth: 25,
        automaticallyImplyLeading: true,
        title: Text(widget.categoryName),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => Navigator.of(context).pushNamed('/search'),
          ),
          const SizedBox(
            width: 10,
          ),
        ],
      ),
      body: SafeArea(
          top: false,
          child: Stack(
            children: [
              Row(
                children: [
                  if (showSubCategoryList) ...[
                    Expanded(
                      flex: 1,
                      child: Container(
                        color: Colors.white,
                        height: MediaQuery.of(context).size.height,
                        child: SubCategoryList(
                          categoryId: widget.categoryId,
                          subCategoriesFuture: _subCategoriesFuture,
                          selectedSubCategoryId: _selectedSubCategoryId,
                          onRetry: () => setState(_loadSubCategories),
                          onSubCategorySelected: (subCategory) {
                            _selectSubCategory(subCategory.id);
                          },
                        ),
                      ),
                    ),
                    const SizedBox(
                      width: 10,
                    ),
                  ],
                  Expanded(
                    flex: showSubCategoryList ? 4 : 1,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 10),
                      height: MediaQuery.of(context).size.height,
                      child: ProductsGrid(
                        subCategoryId: _selectedSubCategoryId,
                        subCategoriesFuture: _subCategoriesFuture,
                        onSubCategoriesRetry: () =>
                            setState(_loadSubCategories),
                        categoryName: widget.categoryName,
                        hasSubCategoryRail: showSubCategoryList,
                        scrollController: _productsScrollController,
                      ),
                    ),
                  ),
                  const SizedBox(
                    width: 10,
                  ),
                ],
              ),
              const BottomStickyContainer(),
              ScrollToTopButton(
                controller: _productsScrollController,
                bottomOffset: 82,
              ),
            ],
          )),
    );
  }
}

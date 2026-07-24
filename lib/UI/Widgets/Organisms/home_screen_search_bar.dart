import 'package:flutter/material.dart';
import 'package:yi_app/UI/custom_sliver_delegate.dart';
import 'package:yi_app/app_colors.dart';

class HomeScreenSearchBar extends StatelessWidget {
  const HomeScreenSearchBar({super.key});

  @override
  Widget build(BuildContext context) {
    return SliverPersistentHeader(
      pinned: true,
      delegate: SliverAppBarDelegate(
        minHeight: kToolbarHeight,
        maxHeight: kToolbarHeight,
        child: Container(
          color: Colors.white,
          child: _buildSearchField(context),
        ),
      ),
    );
  }

  Widget _buildSearchField(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: Material(
        color: Colors.white,
        elevation: 1,
        borderRadius: BorderRadius.circular(12),
        child: TextField(
          readOnly: true,
          onTap: () => Navigator.of(context).pushNamed('/search'),
          decoration: InputDecoration(
            hintText: 'Search products, brands, categories',
            filled: true,
            fillColor: AppColors.greyWhiteColor,
            prefixIcon: Icon(
              Icons.search,
              color: Theme.of(context).iconTheme.color,
            ),
            suffixIcon: Icon(
              Icons.tune,
              color: Theme.of(context).iconTheme.color,
            ),
            border: InputBorder.none,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ),
    );
  }
}

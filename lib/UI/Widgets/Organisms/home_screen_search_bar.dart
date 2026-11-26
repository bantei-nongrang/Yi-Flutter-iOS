import 'package:material_ui/material_ui.dart';
import 'package:yi_app/UI/custom_sliver_delegate.dart';

class HomeScreenSearchBar extends StatelessWidget {
  const HomeScreenSearchBar({super.key});

  static const _searchBarHeight = 52.0;
  static const _headerHeight = 64.0;

  @override
  Widget build(BuildContext context) {
    return SliverPersistentHeader(
      pinned: true,
      delegate: SliverAppBarDelegate(
        minHeight: _headerHeight,
        maxHeight: _headerHeight,
        child: Container(
          color: Colors.white,
          child: _buildSearchField(context),
        ),
      ),
    );
  }

  Widget _buildSearchField(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: () => Navigator.of(context).pushNamed('/search'),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            height: _searchBarHeight,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              color: const Color(0xffF7F8FA),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xffE8E8E8)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0D000000),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.search,
                  color: Colors.black,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Search products, brands, categories',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.grey.shade500,
                    ),
                  ),
                ),
                const Icon(
                  Icons.tune,
                  color: Colors.black,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

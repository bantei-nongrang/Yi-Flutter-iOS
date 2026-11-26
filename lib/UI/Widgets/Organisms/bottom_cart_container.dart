import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:yi_app/Providers/cart_provider.dart';

import '../../../app_colors.dart';

class BottomStickyContainer extends StatelessWidget {
  const BottomStickyContainer({
    super.key,
    this.itemCount = 0,
  });

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return Consumer<CartProvider>(
      builder: (context, cart, child) {
        final totalItems = itemCount > 0 ? itemCount : cart.totalItems;
        if (totalItems <= 0) {
          return const SizedBox.shrink();
        }

        return Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
              top: false,
              maintainBottomViewPadding: true,
              child: SizedBox(
                width: double.maxFinite,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10.0, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.greyWhiteColor,
                    borderRadius: BorderRadius.circular(10.0),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '$totalItems ${totalItems == 1 ? 'ITEM' : 'ITEMS'}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.of(context).pushNamed('/cart');
                        },
                        style: TextButton.styleFrom(
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10.0)),
                          backgroundColor: AppColors.primaryGreenColor,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 40.0,
                            vertical: 5,
                          ),
                        ),
                        child: const Text(
                          'View cart',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                          ),
                        ),
                      )
                    ],
                  ),
                ),
              )),
        );
      },
    );
  }
}

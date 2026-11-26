import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:yi_app/Providers/cart_provider.dart';

import '../../../app_colors.dart';

class CartTimeandTotalItemCard extends StatelessWidget {
  const CartTimeandTotalItemCard({
    super.key,
    this.itemCount,
  });

  final int? itemCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(10.0),
          topRight: Radius.circular(10.0),
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 5),
      child: Row(
        children: [
          const Icon(
            Icons.lock_clock,
            color: AppColors.primaryGreenColor,
          ),
          const SizedBox(
            width: 10,
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Delivery in 28 minutes',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Consumer<CartProvider>(
                builder: (context, cart, child) {
                  final count = itemCount ?? cart.totalItems;
                  return Text('$count ${count == 1 ? 'Item' : 'Items'}');
                },
              )
            ],
          ),
        ],
      ),
    );
  }
}

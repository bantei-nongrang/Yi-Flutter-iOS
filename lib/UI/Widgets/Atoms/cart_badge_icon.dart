import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:yi_app/Providers/cart_provider.dart';

class CartBadgeIcon extends StatelessWidget {
  const CartBadgeIcon({
    super.key,
    required this.icon,
    this.iconColor,
  });

  final IconData icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Consumer<CartProvider>(
      builder: (context, cart, _) {
        final totalItems = cart.totalItems;
        final badgeText = totalItems > 99 ? '99+' : '$totalItems';

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(icon, color: iconColor),
            if (totalItems > 0)
              Positioned(
                right: -10,
                top: -6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 18,
                    minHeight: 18,
                  ),
                  decoration: const BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      badgeText,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

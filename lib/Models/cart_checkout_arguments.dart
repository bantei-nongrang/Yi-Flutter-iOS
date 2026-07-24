import 'package:yi_app/Models/cart_summary_model.dart';
import 'package:yi_app/Models/user_address.dart';

class CartCheckoutArguments {
  const CartCheckoutArguments({
    required this.address,
    this.summary,
  });

  final UserAddress address;
  final CartSummaryModel? summary;
}

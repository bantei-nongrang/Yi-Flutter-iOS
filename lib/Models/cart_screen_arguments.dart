import 'package:yi_app/Models/user_address.dart';

class CartScreenArguments {
  const CartScreenArguments({
    this.selectedAddress,
    this.forceSelection = false,
  });

  final UserAddress? selectedAddress;
  final bool forceSelection;
}

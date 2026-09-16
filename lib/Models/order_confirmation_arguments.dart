import 'package:yi_app/Models/user_address.dart';

class OrderConfirmationArguments {
  const OrderConfirmationArguments({
    required this.address,
    this.orderId,
    this.orderNo,
    this.deliveryTime,
    this.productImageUrls = const [],
    this.itemCount = 0,
  });

  final UserAddress address;
  final int? orderId;
  final String? orderNo;
  final String? deliveryTime;
  final List<String> productImageUrls;
  final int itemCount;
}

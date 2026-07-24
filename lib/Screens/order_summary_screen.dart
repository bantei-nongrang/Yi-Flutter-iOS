import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:yi_app/Models/cart_summary_model.dart';
import 'package:yi_app/Models/order_detail_model.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/order_api_service.dart';
import 'package:yi_app/app_colors.dart';
import '../UI/Widgets/Atoms/card_order_details.dart';
import '../UI/Widgets/Organisms/card_cart_prices_detail.dart';
import '../UI/Widgets/Organisms/order_summary_screen_product_details_card.dart';

class OrderSummaryScreen extends StatefulWidget {
  const OrderSummaryScreen({
    super.key,
    this.arguments,
  });

  final Object? arguments;

  @override
  State<OrderSummaryScreen> createState() => _OrderSummaryScreenState();
}

class _OrderSummaryScreenState extends State<OrderSummaryScreen> {
  final AuthTokenStorage _authTokenStorage = AuthTokenStorage();
  final OrderApiService _orderApiService = OrderApiService();
  late final int? _orderDetailId;
  late Future<OrderDetailModel?> _orderDetailFuture;

  @override
  void initState() {
    super.initState();
    _orderDetailId = _extractOrderDetailId(widget.arguments);
    _orderDetailFuture = _orderDetailId == null
        ? Future<OrderDetailModel?>.value(null)
        : _fetchOrderDetail();
  }

  int? _extractOrderDetailId(Object? arguments) {
    if (arguments is int) return arguments;
    if (arguments is String) return int.tryParse(arguments);
    if (arguments is Map) {
      final raw = arguments['order_detail_id'] ??
          arguments['orderDetailId'] ??
          arguments['order_id'] ??
          arguments['orderId'] ??
          arguments['id'];
      return int.tryParse(raw?.toString() ?? '');
    }
    return null;
  }

  Future<OrderDetailModel?> _fetchOrderDetail() async {
    final orderDetailId = _orderDetailId;
    if (orderDetailId == null) return null;

    final sanctumToken = await _authTokenStorage.readSanctumToken();
    if (sanctumToken == null || sanctumToken.isEmpty) {
      throw StateError('Please login to view order details');
    }

    return _orderApiService.fetchOrderDetail(
      sanctumToken: sanctumToken,
      orderDetailId: orderDetailId,
    );
  }

  void _retry() {
    setState(() {
      _orderDetailFuture = _fetchOrderDetail();
    });
  }

  Future<void> _showCancelDialog(OrderDetailModel order) async {
    String inputReason = '';

    final reason = await showDialog<String?>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Cancel order'),
          content: TextField(
            onChanged: (value) {
              inputReason = value;
            },
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Reason',
              hintText: 'Tell us why you want to cancel this order',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(null),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primaryColor,
              ),
              child: const Text("Don't cancel"),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(inputReason.trim());
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreenColor,
                foregroundColor: Colors.white,
              ),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );

    final reasonText = reason?.trim() ?? '';

    if (reasonText.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a cancel reason')),
      );
      return;
    }

    final sanctumToken = await _authTokenStorage.readSanctumToken();
    if (sanctumToken == null || sanctumToken.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to cancel this order')),
      );
      return;
    }

    try {
      await _orderApiService.cancelOrder(
        sanctumToken: sanctumToken,
        orderId: order.orderId,
        reason: reasonText,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Order cancelled successfully')),
      );
      _retry();
    } on DioException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.response?.data?.toString() ?? 'Failed to cancel order',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.greyWhiteColor,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.white,
        title: const Text('Order Details'),
      ),
      body: _orderDetailId == null
          ? ListView(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
              physics: const BouncingScrollPhysics(),
              children: const [
                OrderSummaryProductsDetails(),
                CartPriceDetailWidget(),
                OrderDetailsCard(),
                SizedBox(
                  height: 100,
                ),
              ],
            )
          : FutureBuilder<OrderDetailModel?>(
              future: _orderDetailFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  final message = snapshot.error is DioException
                      ? 'Failed to load order details'
                      : snapshot.error.toString();

                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            message,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _retry,
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.primaryColor,
                            ),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final order = snapshot.data;
                if (order == null) {
                  return const Center(
                    child: Text('No order details available'),
                  );
                }

                return Stack(
                  children: [
                    ListView(
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 10,
                      ),
                      physics: const BouncingScrollPhysics(),
                      children: [
                        _OrderHeader(order: order),
                        _ProductDetailsCard(order: order),
                        _BillDetailsCard(summary: order.summary),
                        _AddressCard(address: order.address),
                        _OrderMetaCard(order: order),
                        const SizedBox(height: 100),
                      ],
                    ),
                    if (_BottomOrderActions.canCancelOrder(order))
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: _BottomOrderActions(
                          order: order,
                          onCancelPressed: _showCancelDialog,
                        ),
                      ),
                  ],
                );
              },
            ),
    );
  }
}

class _OrderHeader extends StatelessWidget {
  const _OrderHeader({required this.order});

  final OrderDetailModel order;

  @override
  Widget build(BuildContext context) {
    final totalQuantity = order.products.fold<int>(
      0,
      (sum, item) => sum + item.quantity,
    );

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (order.deliveryTime.trim().isNotEmpty) ...[
            Text(
              'Expected delivery: ${order.deliveryTime}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
          ],
          Text(
            'Order No: ${order.orderNo}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            order.orderedAt,
            style: const TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 4),
          Text(
            '$totalQuantity item${totalQuantity == 1 ? '' : 's'} in this order',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          if (order.cancelReason != null &&
              order.cancelReason!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Cancel reason: ${order.cancelReason}',
              style: const TextStyle(color: Colors.red),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProductDetailsCard extends StatelessWidget {
  const _ProductDetailsCard({required this.order});

  final OrderDetailModel order;

  @override
  Widget build(BuildContext context) {
    final products = order.products;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Items',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          const SizedBox(height: 10),
          if (products.isEmpty)
            const Text('No products available')
          else
            Column(
              children: [
                for (var index = 0; index < products.length; index++) ...[
                  _ProductLineItem(product: products[index]),
                  if (index != products.length - 1)
                    Divider(color: Colors.grey.shade200, height: 20),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _ProductLineItem extends StatelessWidget {
  const _ProductLineItem({required this.product});

  final OrderDetailProductModel product;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _OrderImage(imageUrl: product.productImage),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                product.productName,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text('Qty: ${product.quantity}'),
              Text('Unit price: ${product.unitPrice}'),
              Text('Total price: ${product.totalPrice}'),
              if (product.fashionVariant != null) ...[
                const SizedBox(height: 6),
                Text(
                  'Size: ${product.fashionVariant!.label}',
                ),
              ],
              if (product.otherVariant != null) ...[
                const SizedBox(height: 6),
                Text(
                  'Variant: ${product.otherVariant!.label}',
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _BillDetailsCard extends StatelessWidget {
  const _BillDetailsCard({required this.summary});

  final OrderDetailSummaryModel summary;

  @override
  Widget build(BuildContext context) {
    return CartPriceDetailWidget(
      summary: CartPriceSummaryModel(
        subtotal: double.tryParse(summary.subtotal) ?? 0,
        distanceKm: 0,
        deliveryCharge: double.tryParse(summary.deliveryCharge) ?? 0,
        platformFee: double.tryParse(summary.platformFee) ?? 0,
        carryBagFee: double.tryParse(summary.carryBagFee) ?? 0,
        lateNightCharge: double.tryParse(summary.lateNightCharge) ?? 0,
        grandTotal: double.tryParse(summary.totalAmount) ??
            (double.tryParse(summary.subtotal) ?? 0),
      ),
    );
  }
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({required this.address});

  final OrderDetailAddressModel address;

  @override
  Widget build(BuildContext context) {
    final lines = [
      address.addressLine1,
      address.addressLine2,
      address.locality,
      address.district,
      address.pinCode,
    ].where((value) => value.trim().isNotEmpty).join(', ');

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Delivery Address',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          const SizedBox(height: 8),
          Text(address.fullName),
          Text(lines),
          if (address.mobileNumber.isNotEmpty) Text(address.mobileNumber),
        ],
      ),
    );
  }
}

class _OrderMetaCard extends StatelessWidget {
  const _OrderMetaCard({required this.order});

  final OrderDetailModel order;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Order Details',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          const SizedBox(height: 8),
          Text('Status: ${order.orderStatus}'),
          Text('Order ID: ${order.orderId}'),
          if (order.paymentMethod.trim().isNotEmpty)
            Text('Payment method: ${order.paymentMethod}'),
        ],
      ),
    );
  }
}

class _BottomOrderActions extends StatelessWidget {
  const _BottomOrderActions({
    required this.order,
    required this.onCancelPressed,
  });

  final OrderDetailModel order;
  final Future<void> Function(OrderDetailModel order) onCancelPressed;

  static bool canCancelOrder(OrderDetailModel order) {
    return order.orderStatus.trim().toLowerCase() == 'order placed' &&
        order.paymentMethod.trim().toLowerCase() == 'cod';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(10),
          topRight: Radius.circular(10),
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton(
            onPressed: () => onCancelPressed(order),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
              foregroundColor: AppColors.primaryColor,
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            child: const Text('Cancel Order'),
          ),
        ],
      ),
    );
  }
}

class _OrderImage extends StatelessWidget {
  const _OrderImage({required this.imageUrl});

  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    if (url == null || url.isEmpty) {
      return Container(
        height: 72,
        width: 72,
        color: AppColors.greyWhiteColor,
        child: const Icon(Icons.image_not_supported_outlined),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.network(
        url,
        height: 72,
        width: 72,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            height: 72,
            width: 72,
            color: AppColors.greyWhiteColor,
            child: const Icon(Icons.image_not_supported_outlined),
          );
        },
      ),
    );
  }
}

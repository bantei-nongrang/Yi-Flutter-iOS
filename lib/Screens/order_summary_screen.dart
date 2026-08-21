import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:yi_app/Models/cart_summary_model.dart';
import 'package:yi_app/Models/order_detail_model.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/order_api_service.dart';
import 'package:yi_app/Services/product_api_service.dart';
import 'package:yi_app/app_colors.dart';
import '../UI/Widgets/Organisms/card_cart_prices_detail.dart';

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
  late final String? _orderNo;
  late Future<OrderDetailModel?> _orderDetailFuture;

  @override
  void initState() {
    super.initState();
    _orderDetailId = _extractOrderDetailId(widget.arguments);
    _orderNo = _extractOrderNo(widget.arguments);
    _orderDetailFuture = _resolveOrderDetail();
  }

  int? _extractOrderDetailId(Object? arguments) {
    if (arguments is int) return arguments;
    if (arguments is String) return int.tryParse(arguments);
    if (arguments is Map) {
      final raw = _readOrderIdValue(arguments);
      return int.tryParse(raw?.toString() ?? '');
    }
    return null;
  }

  Object? _readOrderIdValue(Map arguments) {
    final direct = arguments['order_detail_id'] ??
        arguments['orderDetailId'] ??
        arguments['order_id'] ??
        arguments['orderId'] ??
        arguments['id'];
    if (direct != null) return direct;

    for (final nestedKey in const ['data', 'order', 'payload', 'route_args']) {
      final nested = arguments[nestedKey];
      if (nested is Map) {
        final nestedValue = _readOrderIdValue(nested);
        if (nestedValue != null) return nestedValue;
      }
    }

    return arguments['order_no'] ?? arguments['orderNo'];
  }

  String? _extractOrderNo(Object? arguments) {
    if (arguments is Map) {
      final raw = arguments['order_no'] ?? arguments['orderNo'];
      final text = raw?.toString().trim() ?? '';
      return text.isEmpty ? null : text;
    }

    if (arguments is String) {
      final text = arguments.trim();
      return text.isEmpty ? null : text;
    }

    if (arguments is int) {
      return arguments.toString();
    }

    return null;
  }

  Future<OrderDetailModel?> _resolveOrderDetail() async {
    final directOrderId = _orderDetailId;
    if (directOrderId != null) {
      return _fetchOrderDetailById(directOrderId);
    }

    final orderNo = _orderNo?.trim();
    if (orderNo == null || orderNo.isEmpty) {
      return null;
    }

    final sanctumToken = await _authTokenStorage.readSanctumToken();
    if (sanctumToken == null || sanctumToken.isEmpty) {
      throw StateError('Please login to view order details');
    }

    final orders = await _orderApiService.fetchOrders(
      sanctumToken: sanctumToken,
    );

    for (final order in orders) {
      if (order.orderNo.trim() == orderNo) {
        return _fetchOrderDetailById(order.orderId);
      }
    }

    return null;
  }

  Future<OrderDetailModel?> _fetchOrderDetailById(int orderDetailId) async {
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
      _orderDetailFuture = _resolveOrderDetail();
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
    final shouldAttemptResolution = _orderDetailId != null || _orderNo != null;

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
      body: !shouldAttemptResolution
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.receipt_long_outlined,
                      size: 56,
                      color: Colors.black38,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Order details are unavailable',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'The notification did not include an order ID or order number that we could resolve.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryGreenColor,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Go back'),
                    ),
                  ],
                ),
              ),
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
                    child: Text('Could not resolve this order'),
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
    final canReview = order.orderStatus.trim().toLowerCase() == 'delivered';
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
                  _ProductLineItem(
                    product: products[index],
                    canReview: canReview,
                  ),
                  if (index != products.length - 1)
                    Divider(color: Colors.grey.shade200, height: 20),
                ],
              ],
            ),
          if (!canReview && products.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'You can add reviews after this order is delivered.',
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProductLineItem extends StatelessWidget {
  const _ProductLineItem({
    required this.product,
    required this.canReview,
  });

  final OrderDetailProductModel product;
  final bool canReview;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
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
        ),
        if (canReview && product.productId > 0) ...[
          const SizedBox(height: 12),
          _OrderReviewComposer(
            productId: product.productId,
            productName: product.productName,
          ),
        ],
      ],
    );
  }
}

class _OrderReviewComposer extends StatefulWidget {
  const _OrderReviewComposer({
    required this.productId,
    required this.productName,
  });

  final int productId;
  final String productName;

  @override
  State<_OrderReviewComposer> createState() => _OrderReviewComposerState();
}

class _OrderReviewComposerState extends State<_OrderReviewComposer> {
  final AuthTokenStorage _authTokenStorage = AuthTokenStorage();
  final ProductApiService _productApiService = ProductApiService();
  final TextEditingController _reviewController = TextEditingController();

  int _selectedRating = 5;
  bool _isSubmitting = false;
  bool _hasSubmitted = false;

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  Future<void> _submitReview() async {
    if (_isSubmitting || _hasSubmitted) return;

    final sanctumToken = await _authTokenStorage.readSanctumToken();
    if (sanctumToken == null || sanctumToken.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to submit a review')),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      await _productApiService.submitProductReview(
        sanctumToken: sanctumToken,
        productId: widget.productId,
        rating: _selectedRating,
        review: _reviewController.text.trim(),
      );

      if (!mounted) return;

      _reviewController.clear();
      setState(() {
        _hasSubmitted = true;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Review submitted successfully')),
      );
    } on DioException catch (exception) {
      if (!mounted) return;
      final responseData = exception.response?.data;
      final message =
          responseData is Map ? responseData['message']?.toString() : null;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message ?? 'Failed to submit review')),
      );
    } catch (exception) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(exception.toString())),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hasSubmitted) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xffF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.black12),
        ),
        child: Row(
          children: [
            const Icon(Icons.verified, color: AppColors.primaryGreenColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Review submitted for ${widget.productName.isEmpty ? 'this item' : widget.productName}.',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xffF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Add a review',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            widget.productName,
            style: TextStyle(
              color: Colors.grey.shade700,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: List.generate(
              5,
              (index) {
                final rating = index + 1;
                final isSelected = rating <= _selectedRating;
                return GestureDetector(
                  onTap: _isSubmitting
                      ? null
                      : () {
                          setState(() {
                            _selectedRating = rating;
                          });
                        },
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Icon(
                      isSelected ? Icons.star : Icons.star_border,
                      color: Colors.amber,
                      size: 28,
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reviewController,
            enabled: !_isSubmitting,
            maxLines: 3,
            textInputAction: TextInputAction.newline,
            decoration: InputDecoration(
              hintText: 'Write your review (optional)',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.black12),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: AppColors.primaryGreenColor.withOpacity(0.8),
                ),
              ),
              fillColor: Colors.white,
              filled: true,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : _submitReview,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreenColor,
                foregroundColor: Colors.white,
              ),
              child: _isSubmitting
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Submit review'),
            ),
          ),
        ],
      ),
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
        distanceLabel: '',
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

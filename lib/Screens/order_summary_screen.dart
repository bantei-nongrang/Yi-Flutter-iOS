import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:yi_app/Models/cart_summary_model.dart';
import 'package:yi_app/Models/order_detail_model.dart';
import 'package:yi_app/Models/product_detail_model.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/auth_api_service.dart';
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
  final AuthApiService _authApiService = AuthApiService();
  final OrderApiService _orderApiService = OrderApiService();
  late final int? _orderDetailId;
  late final String? _orderNo;
  late Future<OrderDetailModel?> _orderDetailFuture;
  Map<String, dynamic>? _currentUserProfile;

  @override
  void initState() {
    super.initState();
    _orderDetailId = _extractOrderDetailId(widget.arguments);
    _orderNo = _extractOrderNo(widget.arguments);
    _orderDetailFuture = _resolveOrderDetail();
    _loadCurrentUserProfile();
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

  Future<void> _loadCurrentUserProfile() async {
    try {
      final sanctumToken = await _authTokenStorage.readSanctumToken();
      if (sanctumToken == null || sanctumToken.isEmpty) return;

      final response = await _authApiService.profile(
        sanctumToken: sanctumToken,
      );
      final profile = _authApiService.extractUserData(response.data);
      if (!mounted || profile == null) return;

      setState(() {
        _currentUserProfile = profile;
      });
    } catch (_) {
      // Hide review ownership actions when the profile cannot be loaded.
    }
  }

  String get _currentUserName {
    final profile = _currentUserProfile;
    if (profile == null) return '';

    final rawName =
        profile['name'] ?? profile['full_name'] ?? profile['fullName'];
    return rawName?.toString().trim() ?? '';
  }

  void _retry() {
    setState(() {
      _orderDetailFuture = _resolveOrderDetail();
    });
  }

  Future<void> _showCancelDialog(OrderDetailProductModel product) async {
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
        orderDetailId: product.orderDetailId!,
        reason: reasonText,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Item cancelled successfully')),
      );
      _retry();
    } on DioException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.response?.data?.toString() ?? 'Failed to cancel item',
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
                        _ProductDetailsCard(
                          order: order,
                          currentUserName: _currentUserName,
                          onCancelPressed: _showCancelDialog,
                        ),
                        _BillDetailsCard(summary: order.summary),
                        _PaymentMethodCard(order: order),
                        _AddressCard(address: order.address),
                        const SizedBox(height: 100),
                      ],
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
    final productCount = order.productCount;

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
            '$productCount item${productCount == 1 ? '' : 's'} in this order',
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
  const _ProductDetailsCard({
    required this.order,
    required this.currentUserName,
    required this.onCancelPressed,
  });

  final OrderDetailModel order;
  final String currentUserName;
  final Future<void> Function(OrderDetailProductModel product) onCancelPressed;

  @override
  Widget build(BuildContext context) {
    final products = order.products;
    final isOrderDelivered = _isDeliveredStatus(order.orderStatus);
    final canReview = isOrderDelivered ||
        products.any((product) => _isDeliveredStatus(product.orderStatus));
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
                    canReview: isOrderDelivered ||
                        _isDeliveredStatus(products[index].orderStatus),
                    currentUserName: currentUserName,
                    onCancelPressed: () => onCancelPressed(products[index]),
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
    required this.currentUserName,
    required this.onCancelPressed,
  });

  final OrderDetailProductModel product;
  final bool canReview;
  final String currentUserName;
  final VoidCallback onCancelPressed;

  bool get _canTrack =>
      product.orderDetailId != null &&
      product.orderDetailId! > 0 &&
      !_isCancelled;

  bool get _isCancelled {
    final status = product.orderStatus.trim().toLowerCase();
    return status == 'cancelled' || status == 'canceled';
  }

  bool get _canCancel {
    final status = product.orderStatus.trim().toLowerCase();
    return _canTrack &&
        status.isNotEmpty &&
        status != 'delivered' &&
        status != 'cancelled' &&
        status != 'canceled';
  }

  @override
  Widget build(BuildContext context) {
    final statusLabel = product.orderStatus.trim().isEmpty
        ? 'Processing'
        : product.orderStatus.trim();
    final statusColor = _statusColor(statusLabel);
    final deliveredDate = product.deliveredDate?.trim() ?? '';
    final deliveryTime = product.deliveryTime?.trim() ?? '';
    final cancelReason = product.cancelReason?.trim() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (deliveryTime.isNotEmpty) ...[
          Text(
            'Expected Delivery time: $deliveryTime',
            style: TextStyle(
              color: Colors.grey.shade800,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _OrderImage(imageUrl: product.productImage),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 2,
                    children: [
                      Text(
                        product.productName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (_productVariantLabel(product).isNotEmpty)
                        Text(
                          _productVariantLabel(product),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('Qty: ${product.quantity}'),
                  Text('Unit price: ₹${product.unitPrice}'),
                  Text('Total price: ₹${product.totalPrice}'),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _StatusChip(
                        label: statusLabel,
                        color: statusColor,
                      ),
                      if (deliveredDate.isNotEmpty)
                        _DateChip(label: 'Delivered on $deliveredDate'),
                      if (cancelReason.isNotEmpty)
                        _ReasonChip(label: cancelReason),
                    ],
                  ),
                  if (!_isCancelled) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _canCancel ? onCancelPressed : null,
                            icon: const Icon(Icons.cancel_outlined, size: 18),
                            label: const Text('Cancel'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red.shade700,
                              side: BorderSide(
                                color: Colors.red.shade200,
                              ),
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _canTrack
                                ? () {
                                    Navigator.of(context).pushNamed(
                                      '/order/track',
                                      arguments: {
                                        'order_detail_id':
                                            product.orderDetailId,
                                        'product_name': product.productName,
                                      },
                                    );
                                  }
                                : null,
                            icon: const Icon(Icons.location_on_outlined,
                                size: 18),
                            label: const Text('Track'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryGreenColor,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor:
                                  AppColors.primaryGreenColor.withOpacity(0.4),
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 0,
                            ),
                          ),
                        ),
                      ],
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
            currentUserName: currentUserName,
          ),
        ],
      ],
    );
  }
}

Color _statusColor(String status) {
  final normalized = status.trim().toLowerCase();
  if (normalized == 'delivered') return AppColors.primaryGreenColor;
  if (normalized == 'cancelled' || normalized == 'canceled') {
    return Colors.red.shade700;
  }
  if (normalized.contains('ship') || normalized.contains('dispatch')) {
    return Colors.blue.shade700;
  }
  if (normalized.contains('pending') || normalized.contains('placed')) {
    return Colors.orange.shade700;
  }
  return AppColors.primaryColor;
}

bool _isDeliveredStatus(String status) {
  final normalized =
      status.trim().toLowerCase().replaceAll(RegExp(r'[_-]+'), ' ');
  return normalized.split(' ').contains('delivered');
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(Icons.local_shipping_outlined, size: 14, color: color),
      label: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      backgroundColor: color.withOpacity(0.1),
      side: BorderSide(color: color.withOpacity(0.2)),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

class _DateChip extends StatelessWidget {
  const _DateChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: const Icon(Icons.event_outlined, size: 14),
      label: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      backgroundColor: AppColors.greyWhiteColor,
      side: BorderSide(color: Colors.grey.shade200),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

class _ReasonChip extends StatelessWidget {
  const _ReasonChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: const Icon(Icons.info_outline, size: 14),
      label: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      backgroundColor: const Color(0xffFEF3C7),
      side: BorderSide(color: const Color(0xffFBBF24).withOpacity(0.35)),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

String _productVariantLabel(OrderDetailProductModel product) {
  final fashionVariant = product.fashionVariant?.label.trim() ?? '';
  if (fashionVariant.isNotEmpty) {
    return fashionVariant;
  }

  final otherVariant = product.otherVariant?.label.trim() ?? '';
  if (otherVariant.isNotEmpty) {
    return otherVariant;
  }

  return '';
}

class _OrderReviewComposer extends StatefulWidget {
  const _OrderReviewComposer({
    required this.productId,
    required this.productName,
    required this.currentUserName,
  });

  final int productId;
  final String productName;
  final String currentUserName;

  @override
  State<_OrderReviewComposer> createState() => _OrderReviewComposerState();
}

class _OrderReviewComposerState extends State<_OrderReviewComposer> {
  final AuthTokenStorage _authTokenStorage = AuthTokenStorage();
  final ProductApiService _productApiService = ProductApiService();
  late Future<ProductDetailModel> _productDetailFuture;

  ProductReviewModel? _myReview;

  @override
  void initState() {
    super.initState();
    _productDetailFuture = _loadProductDetail();
  }

  @override
  void didUpdateWidget(covariant _OrderReviewComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.productId != widget.productId ||
        oldWidget.currentUserName != widget.currentUserName) {
      _productDetailFuture = _loadProductDetail();
    }
  }

  Future<ProductDetailModel> _loadProductDetail() async {
    final detail =
        await _productApiService.fetchProductDetail(widget.productId);
    if (mounted) {
      setState(() {
        _myReview = _findMyReview(detail.reviews);
      });
    }
    return detail;
  }

  ProductReviewModel? _findMyReview(List<ProductReviewModel> reviews) {
    final currentName = widget.currentUserName.trim().toLowerCase();
    if (currentName.isEmpty) return null;

    for (final review in reviews) {
      if (review.customerName.trim().toLowerCase() == currentName) {
        return review;
      }
    }

    return null;
  }

  Future<void> _reload() async {
    setState(() {
      _productDetailFuture = _loadProductDetail();
    });
  }

  Future<void> _submitReview({
    required int rating,
    required String review,
  }) async {
    final sanctumToken = await _authTokenStorage.readSanctumToken();
    if (sanctumToken == null || sanctumToken.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to submit a review')),
      );
      return;
    }

    try {
      await _productApiService.submitProductReview(
        sanctumToken: sanctumToken,
        productId: widget.productId,
        rating: rating,
        review: review,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Review submitted successfully')),
      );
      await _reload();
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
    }
  }

  Future<void> _editReview(ProductReviewModel review) async {
    final result = await _showReviewEditor(
      title: 'Edit review',
      initialRating: review.rating.round().clamp(1, 5).toInt(),
      initialReview: review.review,
      confirmLabel: 'Update',
    );

    if (result == null) return;

    final sanctumToken = await _authTokenStorage.readSanctumToken();
    if (sanctumToken == null || sanctumToken.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to update a review')),
      );
      return;
    }

    try {
      await _productApiService.updateProductReview(
        sanctumToken: sanctumToken,
        productId: widget.productId,
        rating: result.rating,
        review: result.review,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Review updated successfully')),
      );
      await _reload();
    } on DioException catch (exception) {
      if (!mounted) return;
      final responseData = exception.response?.data;
      final message =
          responseData is Map ? responseData['message']?.toString() : null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message ?? 'Failed to update review')),
      );
    } catch (exception) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(exception.toString())),
      );
    }
  }

  Future<void> _deleteReview(ProductReviewModel review) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete review'),
          content: const Text('Do you want to delete this review?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (shouldDelete != true) return;

    final sanctumToken = await _authTokenStorage.readSanctumToken();
    if (sanctumToken == null || sanctumToken.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to delete a review')),
      );
      return;
    }

    try {
      await _productApiService.deleteProductReview(
        sanctumToken: sanctumToken,
        reviewId: review.id,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Review deleted successfully')),
      );
      await _reload();
    } on DioException catch (exception) {
      if (!mounted) return;
      final responseData = exception.response?.data;
      final message =
          responseData is Map ? responseData['message']?.toString() : null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message ?? 'Failed to delete review')),
      );
    } catch (exception) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(exception.toString())),
      );
    }
  }

  Future<_ReviewEditorResult?> _showReviewEditor({
    required String title,
    required int initialRating,
    required String initialReview,
    required String confirmLabel,
  }) async {
    var selectedRating = initialRating;

    return showDialog<_ReviewEditorResult>(
      context: context,
      builder: (dialogContext) {
        final reviewController = TextEditingController(
          text: initialReview,
        );

        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(title),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: List.generate(5, (index) {
                        final rating = index + 1;
                        final isSelected = rating <= selectedRating;

                        return GestureDetector(
                          onTap: () {
                            setDialogState(() {
                              selectedRating = rating;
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
                      }),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: reviewController,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Review',
                        hintText: 'Write your review',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop(null);
                  },
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop(
                      _ReviewEditorResult(
                        rating: selectedRating,
                        review: reviewController.text.trim(),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryGreenColor,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(confirmLabel),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ProductDetailModel>(
      future: _productDetailFuture,
      builder: (context, snapshot) {
        final isLoading = snapshot.connectionState == ConnectionState.waiting;
        final detail = snapshot.data;

        if (snapshot.hasError && detail == null) {
          return const SizedBox.shrink();
        }

        final myReview = _myReview;
        if (myReview != null) {
          return _ExistingReviewCard(
            review: myReview,
            isLoading: isLoading,
            onEdit: () => _editReview(myReview),
            onDelete: () => _deleteReview(myReview),
          );
        }

        return _NewReviewComposer(
          productName: widget.productName,
          isLoading: isLoading,
          onSubmit: _submitReview,
        );
      },
    );
  }
}

class _NewReviewComposer extends StatefulWidget {
  const _NewReviewComposer({
    required this.productName,
    required this.isLoading,
    required this.onSubmit,
  });

  final String productName;
  final bool isLoading;
  final Future<void> Function({
    required int rating,
    required String review,
  }) onSubmit;

  @override
  State<_NewReviewComposer> createState() => _NewReviewComposerState();
}

class _NewReviewComposerState extends State<_NewReviewComposer> {
  final TextEditingController _reviewController = TextEditingController();
  int _selectedRating = 5;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;

    setState(() {
      _isSubmitting = true;
    });

    try {
      await widget.onSubmit(
        rating: _selectedRating,
        review: _reviewController.text.trim(),
      );
      if (!mounted) return;
      _reviewController.clear();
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
                  onTap: _isSubmitting || widget.isLoading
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
            enabled: !_isSubmitting && !widget.isLoading,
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
              onPressed: _isSubmitting || widget.isLoading ? null : _submit,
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

class _ExistingReviewCard extends StatelessWidget {
  const _ExistingReviewCard({
    required this.review,
    required this.isLoading,
    required this.onEdit,
    required this.onDelete,
  });

  final ProductReviewModel review;
  final bool isLoading;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xffF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Your review',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                iconSize: 18,
                onSelected: (value) {
                  switch (value) {
                    case 'edit':
                      onEdit();
                      break;
                    case 'delete':
                      onDelete();
                      break;
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem<String>(
                    value: 'edit',
                    child: Text('Edit'),
                  ),
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Text('Delete'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.star, size: 14, color: Colors.amber),
              const SizedBox(width: 2),
              Text(
                review.rating.toStringAsFixed(1),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (isLoading) ...[
                const SizedBox(width: 8),
                const SizedBox(
                  height: 12,
                  width: 12,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ],
            ],
          ),
          if (review.review.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(review.review),
          ],
        ],
      ),
    );
  }
}

class _ReviewEditorResult {
  const _ReviewEditorResult({
    required this.rating,
    required this.review,
  });

  final int rating;
  final String review;
}

class _BillDetailsCard extends StatelessWidget {
  const _BillDetailsCard({required this.summary});

  final OrderDetailSummaryModel summary;

  @override
  Widget build(BuildContext context) {
    return CartPriceDetailWidget(
      showDistance: false,
      summary: CartPriceSummaryModel(
        subtotal: double.tryParse(summary.subtotal) ?? 0,
        totalMrp: double.tryParse(summary.subtotal) ?? 0,
        totalSellingPrice: double.tryParse(summary.subtotal) ?? 0,
        discount: 0,
        // distanceKm: 0,
        // distanceLabel: '',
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

class _PaymentMethodCard extends StatelessWidget {
  const _PaymentMethodCard({required this.order});

  final OrderDetailModel order;

  @override
  Widget build(BuildContext context) {
    final paymentMethod = order.paymentMethod.trim();
    if (paymentMethod.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: RichText(
        text: TextSpan(
          style: DefaultTextStyle.of(context).style.copyWith(
                fontSize: 15,
                color: Colors.black87,
              ),
          children: [
            const TextSpan(
              text: 'Payment method: ',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(
              text: paymentMethod,
              style: const TextStyle(
                fontWeight: FontWeight.normal,
                color: Colors.black,
              ),
            ),
          ],
        ),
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

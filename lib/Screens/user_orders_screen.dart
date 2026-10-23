import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:yi_app/Models/order_list_item_model.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/order_api_service.dart';
import 'package:yi_app/UI/Widgets/Atoms/app_loading.dart';
import 'package:yi_app/app_colors.dart';
import 'package:yi_app/constants.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({
    super.key,
    this.arguments,
  });

  final Object? arguments;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final AuthTokenStorage _authTokenStorage = AuthTokenStorage();
  final OrderApiService _orderApiService = OrderApiService();
  late Future<OrderListResponseModel> _ordersFuture;
  bool _didAutoOpenTargetOrder = false;

  int? get _resolvedTargetOrderId => _extractOrderId(widget.arguments);

  @override
  void initState() {
    super.initState();
    _ordersFuture = _fetchOrders();
  }

  Future<OrderListResponseModel> _fetchOrders() async {
    final sanctumToken = await _authTokenStorage.readSanctumToken();
    if (sanctumToken == null || sanctumToken.isEmpty) {
      throw StateError('Please login to view orders');
    }

    return _orderApiService.fetchOrders(sanctumToken: sanctumToken);
  }

  void _retry() {
    setState(() {
      _ordersFuture = _fetchOrders();
    });
  }

  int? _extractOrderId(Object? arguments) {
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

  void _openOrderDetail(int orderId) {
    Navigator.of(context).pushNamed(
      '/order',
      arguments: {'order_id': orderId},
    );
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
        leadingWidth: 25,
        automaticallyImplyLeading: true,
        title: const Text('Orders'),
      ),
      body: FutureBuilder<OrderListResponseModel>(
        future: _ordersFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppListLoading();
          }

          if (snapshot.hasError) {
            final message = snapshot.error is DioException
                ? 'Failed to load orders'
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

          final ordersResponse = snapshot.data;
          final orders = ordersResponse?.orders ?? [];
          final targetOrderId = _resolvedTargetOrderId;
          if (!_didAutoOpenTargetOrder &&
              targetOrderId != null &&
              orders.any((order) => order.orderId == targetOrderId)) {
            _didAutoOpenTargetOrder = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              _openOrderDetail(targetOrderId);
            });
          }

          if (orders.isEmpty) {
            return RefreshIndicator(
              onRefresh: () async {
                _retry();
                await _ordersFuture;
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                children: [
                  SizedBox(
                    height: MediaQuery.sizeOf(context).height * 0.68,
                    child: const _EmptyOrdersState(),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              _retry();
              await _ordersFuture;
            },
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
              itemCount: orders.length,
              separatorBuilder: (context, index) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                return _OrderCard(
                  order: orders[index],
                  onOpen: _openOrderDetail,
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _EmptyOrdersState extends StatelessWidget {
  const _EmptyOrdersState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'Assets/no-order.png',
              width: 180,
              height: 180,
              fit: BoxFit.contain,
            ),
            const SizedBox(height: 20),
            const Text(
              'Nothing here yet',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Let's get something delivered!",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                height: 1.4,
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.onOpen,
  });

  final OrderListItemModel order;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) {
    final orderDate = order.orderDate ?? order.deliveredDate;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _OrderPreviewImages(
                  imageUrls: order.productImages,
                  overflowCount: math.max(
                    order.remainingProducts,
                    math.max(0, order.productImages.length - 4),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (order.orderStatus != null &&
                          order.orderStatus!.trim().isNotEmpty)
                        Align(
                          alignment: Alignment.centerRight,
                          child: _OrderStatusBadge(
                            label: order.orderStatus!.trim(),
                          ),
                        ),
                      if (order.orderStatus != null &&
                          order.orderStatus!.trim().isNotEmpty)
                        const SizedBox(height: 5),
                      Text(
                        'Order #${order.orderNo}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (orderDate != null && orderDate.trim().isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(
                          _orderDateLabel(orderDate),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                      if (order.productImages.length > 1) ...[
                        const SizedBox(height: 9),
                        _ProductThumbnailRow(
                          imageUrls: order.productImages,
                          remainingProducts: order.remainingProducts,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _OrderInfoPanel(order: order),
            const SizedBox(height: 14),
            Divider(color: Colors.grey.shade200, height: 1),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Amount',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$appCurrencySybmbol${order.totalAmount}',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: () => onOpen(order.orderId),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                  label: const Text('View Order'),
                  style: FilledButton.styleFrom(
                    foregroundColor: const Color(0xffB95B16),
                    backgroundColor: const Color(0xffFFF0E5),
                    elevation: 0,
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderPreviewImages extends StatelessWidget {
  const _OrderPreviewImages({
    required this.imageUrls,
    required this.overflowCount,
  });

  final List<String> imageUrls;
  final int overflowCount;

  @override
  Widget build(BuildContext context) {
    if (imageUrls.isEmpty) {
      return Container(
        height: 68,
        width: 68,
        decoration: BoxDecoration(
          color: AppColors.greyWhiteColor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.inventory_2_outlined),
      );
    }

    final visibleImages = imageUrls.take(4).toList();

    return SizedBox(
      height: 68,
      width: 68,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: _PreviewTile(
                imageUrl: visibleImages.first,
                fit: BoxFit.contain,
                backgroundColor: Colors.white,
              ),
            ),
            if (visibleImages.length > 1)
              Positioned(
                top: 0,
                right: 0,
                width: 32,
                height: 32,
                child: _PreviewTile(imageUrl: visibleImages[1]),
              ),
            if (visibleImages.length > 2)
              Positioned(
                bottom: 0,
                left: 0,
                width: 32,
                height: 32,
                child: _PreviewTile(imageUrl: visibleImages[2]),
              ),
            if (visibleImages.length > 3)
              Positioned(
                bottom: 0,
                right: 0,
                width: 32,
                height: 32,
                child: _PreviewTile(
                  imageUrl: visibleImages[3],
                  overflowCount: overflowCount,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PreviewTile extends StatelessWidget {
  const _PreviewTile({
    required this.imageUrl,
    this.fit = BoxFit.cover,
    this.backgroundColor = AppColors.greyWhiteColor,
    this.overflowCount = 0,
  });

  final String imageUrl;
  final BoxFit fit;
  final Color backgroundColor;
  final int overflowCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: backgroundColor,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.network(
            imageUrl,
            fit: fit,
            errorBuilder: (context, error, stackTrace) {
              return Container(
                color: AppColors.greyWhiteColor,
                child: const Icon(Icons.inventory_2_outlined, size: 18),
              );
            },
          ),
          if (overflowCount > 0)
            Container(
              color: Colors.black.withOpacity(0.55),
              alignment: Alignment.center,
              child: Text(
                '+$overflowCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(label),
      backgroundColor: AppColors.greyWhiteColor,
      labelStyle: const TextStyle(fontSize: 12),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

class _PaymentStatusChip extends StatelessWidget {
  const _PaymentStatusChip({required this.label});

  final String label;

  Color get _color {
    final normalized = label.trim().toLowerCase();
    if (normalized.contains('paid') ||
        normalized.contains('success') ||
        normalized.contains('completed')) {
      return AppColors.primaryGreenColor;
    }
    if (normalized.contains('pending') || normalized.contains('processing')) {
      return Colors.orange.shade700;
    }
    if (normalized.contains('fail') ||
        normalized.contains('cancel') ||
        normalized.contains('declined')) {
      return Colors.red.shade700;
    }
    if (normalized.contains('refund')) {
      return Colors.blue.shade700;
    }
    return AppColors.primaryColor;
  }

  @override
  Widget build(BuildContext context) {
    final color = _color;

    return Chip(
      avatar: Icon(Icons.payments_outlined, size: 14, color: color),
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

class _OrderStatusBadge extends StatelessWidget {
  const _OrderStatusBadge({required this.label});

  final String label;

  Color get _color {
    switch (label.toLowerCase()) {
      case 'completed':
      case 'delivered':
        return const Color(0xff23815A);
      case 'cancelled':
        return const Color(0xffC2414E);
      case 'partial':
        return const Color(0xffC96A20);
      case 'pending':
        return const Color(0xffAA7612);
      default:
        return Colors.grey.shade700;
    }
  }

  IconData get _icon {
    switch (label.toLowerCase()) {
      case 'completed':
      case 'delivered':
        return Icons.check_circle_outline;
      case 'cancelled':
        return Icons.cancel_outlined;
      case 'partial':
        return Icons.pending_outlined;
      case 'pending':
        return Icons.schedule_outlined;
      default:
        return Icons.receipt_long_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _color;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(50),
        border: Border.all(color: color.withOpacity(0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              height: 1,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

String _orderDateLabel(String value) {
  final parsedDate = DateTime.tryParse(value);
  if (parsedDate == null) return 'Order date: $value';

  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return 'Order date: ${parsedDate.day} ${months[parsedDate.month - 1]} ${parsedDate.year}';
}

String _paymentMethodLabel(OrderListItemModel order) {
  final value = (order.paymentMethod ?? order.paymentStatus ?? '').trim();
  final normalized = value.toLowerCase();

  if (normalized.contains('cod') || normalized.contains('cash on delivery')) {
    return 'Cash on Delivery';
  }
  if (normalized.contains('razorpay')) return 'Paid by Razorpay';
  return value.isEmpty ? 'Payment pending' : value;
}

IconData _paymentIcon(OrderListItemModel order) {
  final value = (order.paymentMethod ?? order.paymentStatus ?? '').toLowerCase();
  if (value.contains('cod') || value.contains('cash')) {
    return Icons.payments_outlined;
  }
  return Icons.account_balance_wallet_outlined;
}

class _ProductThumbnailRow extends StatelessWidget {
  const _ProductThumbnailRow({
    required this.imageUrls,
    required this.remainingProducts,
  });

  final List<String> imageUrls;
  final int remainingProducts;

  @override
  Widget build(BuildContext context) {
    final thumbnails = imageUrls.skip(1).take(4).toList();
    final extraCount = math.max(
      remainingProducts,
      math.max(0, imageUrls.length - 5),
    );

    return SizedBox(
      height: 32,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: thumbnails.length + (extraCount > 0 ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(width: 7),
        itemBuilder: (context, index) {
          if (index == thumbnails.length) {
            return Container(
              width: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xffFFF0E5),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                '+$extraCount',
                style: const TextStyle(
                  color: Color(0xffB95B16),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            );
          }

          return ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: SizedBox(
              width: 32,
              child: _PreviewTile(
                imageUrl: thumbnails[index],
                backgroundColor: AppColors.greyWhiteColor,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _OrderInfoPanel extends StatelessWidget {
  const _OrderInfoPanel({required this.order});

  final OrderListItemModel order;

  @override
  Widget build(BuildContext context) {
    final itemLabel = '${order.productCount} item'
        '${order.productCount == 1 ? '' : 's'}';
    final paymentLabel = _paymentMethodLabel(order);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xffF6F7F9),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          Expanded(
            child: _OrderInfoItem(
              icon: Icons.inventory_2_outlined,
              label: itemLabel,
            ),
          ),
          Container(width: 1, height: 24, color: Colors.grey.shade300),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 11),
              child: _OrderInfoItem(
                icon: _paymentIcon(order),
                label: paymentLabel,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderInfoItem extends StatelessWidget {
  const _OrderInfoItem({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 17, color: Colors.grey.shade700),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.grey.shade800,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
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
      body: SafeArea(
          top: false,
          child: FutureBuilder<OrderListResponseModel>(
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
                child:
                    OrderHistoryList(orders: orders, onOpen: _openOrderDetail),
              );
            },
          )),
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

/// The viewport determines the compact card height; content can grow for
/// accessibility rather than being clipped to a fixed list extent.
class OrderHistoryList extends StatelessWidget {
  const OrderHistoryList(
      {super.key, required this.orders, required this.onOpen});

  final List<OrderListItemModel> orders;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cardHeight =
              math.max(0.0, (constraints.maxHeight - 24 - 3 * 8) / 4);
          return ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.all(12),
            itemCount: orders.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) => _OrderCard(
              order: orders[index],
              onOpen: onOpen,
              minHeight: cardHeight,
            ),
          );
        },
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.onOpen,
    required this.minHeight,
  });

  final OrderListItemModel order;
  final ValueChanged<int> onOpen;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 16;
    final status = order.orderStatus?.trim();
    final heading = Text(
      '#${order.orderNo}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
          fontSize: 14, height: 1.2, fontWeight: FontWeight.w600),
    );
    final badge = status == null || status.isEmpty
        ? null
        : _OrderStatusBadge(label: status);
    final total = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Total Amount',
            style: TextStyle(
                fontSize: 10, height: 1.2, color: Colors.grey.shade600)),
        Text('$appCurrencySybmbol${order.totalAmount}',
            style: const TextStyle(
                fontSize: 16, height: 1.2, fontWeight: FontWeight.w700)),
      ],
    );
    final action = FilledButton(
      onPressed: () => onOpen(order.orderId),
      style: FilledButton.styleFrom(
        foregroundColor: const Color(0xffB95B16),
        backgroundColor: const Color(0xffFFF0E5),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        minimumSize: const Size(0, 28),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: const TextStyle(
            fontSize: 12, height: 1.2, fontWeight: FontWeight.w600),
      ),
      child: const Text('View Order \u2192'),
    );

    return Container(
      key: ValueKey('order-card-${order.orderId}'),
      constraints: BoxConstraints(minHeight: minHeight),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _OrderPreviewImages(
                imageUrls: order.productImages,
                overflowCount: math.max(order.remainingProducts,
                    math.max(0, order.productImages.length - 4)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                            child: Text('Order',
                                style: TextStyle(
                                    fontSize: 11,
                                    height: 1.2,
                                    color: Colors.grey.shade600))),
                        if (badge != null)
                          Expanded(
                            child: Align(
                              alignment: Alignment.topRight,
                              child: badge,
                            ),
                          ),
                      ],
                    ),
                    heading,
                    const SizedBox(height: 4),
                    _CompactOrderInfo(order: order, largeText: largeText),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Divider(height: 1, thickness: 1, color: Colors.grey.shade200),
          const SizedBox(height: 4),
          if (largeText)
            Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 4,
                children: [total, action])
          else
            Row(children: [
              Expanded(child: total),
              const SizedBox(width: 8),
              action
            ]),
        ],
      ),
    );
  }
}

class _CompactOrderInfo extends StatelessWidget {
  const _CompactOrderInfo({required this.order, required this.largeText});

  final OrderListItemModel order;
  final bool largeText;

  @override
  Widget build(BuildContext context) {
    Widget item(IconData icon, String label) => Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(icon, size: 13, color: Colors.grey.shade600),
            const SizedBox(width: 4),
            Expanded(
                child: Text(label,
                    maxLines: largeText ? null : 1,
                    overflow: largeText ? null : TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 11,
                        height: 1.2,
                        color: Colors.grey.shade700))),
          ],
        );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xffF6F7F9),
        borderRadius: BorderRadius.circular(8),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
                flex: 2,
                child: item(Icons.inventory_2_outlined,
                    '${order.productCount} ${order.productCount == 1 ? 'item' : 'items'}')),
            VerticalDivider(
                width: 10, thickness: 1, color: Colors.grey.shade300),
            Expanded(
                flex: 3,
                child:
                    item(Icons.payments_outlined, _paymentMethodLabel(order))),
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
        height: 64,
        width: 64,
        decoration: BoxDecoration(
          color: AppColors.greyWhiteColor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.inventory_2_outlined),
      );
    }

    final visibleImages = imageUrls.take(4).toList();

    return SizedBox(
      height: 64,
      width: 64,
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
                width: 31,
                height: 31,
                child: _PreviewTile(imageUrl: visibleImages[1]),
              ),
            if (visibleImages.length > 2)
              Positioned(
                bottom: 0,
                left: 0,
                width: 31,
                height: 31,
                child: _PreviewTile(imageUrl: visibleImages[2]),
              ),
            if (visibleImages.length > 3)
              Positioned(
                bottom: 0,
                right: 0,
                width: 31,
                height: 31,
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
              color: Colors.black.withValues(alpha: 0.55),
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
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(50),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon, size: 13, color: color),
          const SizedBox(width: 4),
          Flexible(
              child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              height: 1,
              fontWeight: FontWeight.w700,
            ),
          )),
        ],
      ),
    );
  }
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

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'package:yi_app/Models/order_list_item_model.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/order_api_service.dart';
import 'package:yi_app/app_colors.dart';
import 'package:yi_app/constants.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final AuthTokenStorage _authTokenStorage = AuthTokenStorage();
  final OrderApiService _orderApiService = OrderApiService();
  late Future<List<OrderListItemModel>> _ordersFuture;

  @override
  void initState() {
    super.initState();
    _ordersFuture = _fetchOrders();
  }

  Future<List<OrderListItemModel>> _fetchOrders() async {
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
      body: FutureBuilder<List<OrderListItemModel>>(
        future: _ordersFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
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

          final orders = snapshot.data ?? [];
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
                children: const [
                  SizedBox(height: 140),
                  Center(child: Text('No orders found')),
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
              padding: const EdgeInsets.all(12),
              itemCount: orders.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                return _OrderCard(order: orders[index]);
              },
            ),
          );
        },
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order});

  final OrderListItemModel order;

  @override
  Widget build(BuildContext context) {
    final status = order.status.trim().isEmpty ? 'Unknown' : order.status.trim();
    final normalizedStatus = status.toLowerCase();
    final isDelivered = normalizedStatus == 'delivered';
    final statusColor =
        isDelivered ? AppColors.primaryGreenColor : AppColors.primaryColor;
    final statusIcon = isDelivered
        ? Icons.check_circle
        : normalizedStatus == 'unknown'
            ? Icons.help_outline
            : Icons.local_shipping;
    final itemLabel = '${order.productCount} item'
        '${order.productCount == 1 ? '' : 's'}';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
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
                      Text(
                        'Order #${order.orderNo}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _StatusChip(
                            icon: statusIcon,
                            label: status,
                            color: statusColor,
                          ),
                          _MetaChip(label: itemLabel),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '$appCurrencySybmbol${order.totalAmount}',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (order.deliveredDate != null &&
                          order.deliveredDate!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Delivered on ${order.deliveredDate}',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Divider(color: Colors.grey.shade200, height: 1),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () {
                  Navigator.of(context).pushNamed(
                    '/order',
        arguments: {'order_id': order.orderId},
      );
    },
    style: TextButton.styleFrom(
                  foregroundColor: AppColors.primaryColor,
                ),
                child: const Text('View Order'),
              ),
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
        height: 72,
        width: 72,
        decoration: BoxDecoration(
          color: AppColors.greyWhiteColor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.inventory_2_outlined),
      );
    }

    final visibleImages = imageUrls.take(4).toList();

    return SizedBox(
      height: 72,
      width: 72,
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
                width: 34,
                height: 34,
                child: _PreviewTile(imageUrl: visibleImages[1]),
              ),
            if (visibleImages.length > 2)
              Positioned(
                bottom: 0,
                left: 0,
                width: 34,
                height: 34,
                child: _PreviewTile(imageUrl: visibleImages[2]),
              ),
            if (visibleImages.length > 3)
              Positioned(
                bottom: 0,
                right: 0,
                width: 34,
                height: 34,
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
                  fontSize: 15,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icon, size: 16, color: color),
      label: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
      backgroundColor: color.withOpacity(0.1),
      side: BorderSide(color: color.withOpacity(0.2)),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

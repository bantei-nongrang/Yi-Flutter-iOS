import 'dart:io';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:yi_app/Models/cart_summary_model.dart';
import 'package:yi_app/Models/order_detail_model.dart';
import 'package:yi_app/Models/product_detail_arguments.dart';
import 'package:yi_app/Models/product_detail_model.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/auth_api_service.dart';
import 'package:yi_app/Services/invoice_pdf_service.dart';
import 'package:yi_app/Services/order_api_service.dart';
import 'package:yi_app/Services/product_api_service.dart';
import 'package:yi_app/UI/Widgets/Atoms/app_loading.dart';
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
  final InvoicePdfService _invoicePdfService = InvoicePdfService();
  late final int? _orderDetailId;
  late final String? _orderNo;
  late Future<OrderDetailModel?> _orderDetailFuture;
  Map<String, dynamic>? _currentUserProfile;
  bool _isDownloadingInvoice = false;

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

    final ordersResponse = await _orderApiService.fetchOrders(
      sanctumToken: sanctumToken,
    );

    for (final order in ordersResponse.orders) {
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

  void _openProductDetail(OrderDetailProductModel product) {
    if (product.productId <= 0) return;

    Navigator.of(context).pushNamed(
      '/product/detail',
      arguments: ProductDetailArguments(
        productId: product.productId,
        productName: product.productName,
        price: product.unitPrice,
        imageUrl: product.productImage,
      ),
    );
  }

  Future<void> _downloadInvoice(OrderDetailModel order) async {
    if (_isDownloadingInvoice) return;

    if (!_isOrderFullyDelivered(order)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Invoice is available after every item is delivered'),
        ),
      );
      return;
    }

    try {
      setState(() {
        _isDownloadingInvoice = true;
      });

      final pdfBytes = await _invoicePdfService.buildInvoice(order);
      final fileName = _invoiceFileName(order);
      final file = await _createShareableInvoicePdf(
        bytes: pdfBytes,
        fileName: fileName,
      );

      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      await Share.shareXFiles(
        [
          XFile(
            file.path,
            mimeType: 'application/pdf',
            name: fileName,
          ),
        ],
        subject: 'Invoice ${order.orderNo}',
        text: 'Invoice ${order.orderNo}',
        sharePositionOrigin:
            box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      );

      if (!mounted) return;
      Navigator.of(context).pushNamed(
        '/order/invoice',
        arguments: {'file_path': file.path},
      );

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Invoice ready to save or share'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to download invoice: $error')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isDownloadingInvoice = false;
        });
      }
    }
  }

  Future<File> _createShareableInvoicePdf({
    required List<int> bytes,
    required String fileName,
  }) async {
    final directory = Directory(
      '${Directory.systemTemp.path}${Platform.pathSeparator}yi_invoices',
    );
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }

    final file = File('${directory.path}${Platform.pathSeparator}$fileName');
    return file.writeAsBytes(bytes, flush: true);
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
      body: SafeArea(
          top: false,
          child: !shouldAttemptResolution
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
                      return const AppListLoading();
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
                            if (_isOrderFullyDelivered(order))
                              _InvoiceDownloadCard(
                                isDownloading: _isDownloadingInvoice,
                                onDownloadPressed: () =>
                                    _downloadInvoice(order),
                              ),
                            if (order.trackOrder &&
                                !_isOrderFullyDelivered(order))
                              _TrackOrderButton(
                                onPressed: () {
                                  Navigator.of(context).pushNamed(
                                    '/order/track',
                                    arguments: {
                                      'order_id': order.orderId,
                                      'product_name': 'Order ${order.orderNo}',
                                    },
                                  );
                                },
                              ),
                            _ProductDetailsCard(
                              order: order,
                              currentUserName: _currentUserName,
                              onCancelPressed: _showCancelDialog,
                              onProductPressed: _openProductDetail,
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
                )),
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
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xffE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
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
            const SizedBox(height: 6),
          ],
          Text(
            'Order No: ${order.orderNo}',
            style: const TextStyle(
              fontSize: 14,
              height: 1.18,
              fontWeight: FontWeight.w700,
            ),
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
              fontSize: 16,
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

class _InvoiceDownloadCard extends StatelessWidget {
  const _InvoiceDownloadCard({
    required this.isDownloading,
    required this.onDownloadPressed,
  });

  final bool isDownloading;
  final VoidCallback onDownloadPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Container(
            height: 42,
            width: 42,
            decoration: BoxDecoration(
              color: AppColors.greyWhiteColor,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.receipt_long_outlined),
          ),
          const SizedBox(width: 12),
          const Spacer(),
          ElevatedButton.icon(
            onPressed: isDownloading ? null : onDownloadPressed,
            icon: isDownloading
                ? const AppInlineLoader(size: 16)
                : const Icon(Icons.download_outlined, size: 18),
            label: Text(isDownloading ? 'Preparing' : 'Download invoice'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryGreenColor,
              foregroundColor: Colors.white,
              disabledBackgroundColor:
                  AppColors.primaryGreenColor.withValues(alpha: 0.55),
              disabledForegroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              elevation: 0,
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackOrderButton extends StatelessWidget {
  const _TrackOrderButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primaryGreenColor.withValues(alpha: 0.16),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.near_me_outlined, size: 19),
        label: const Text('Track order'),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryGreenColor,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 48),
          padding: const EdgeInsets.symmetric(
            vertical: 14,
            horizontal: 16,
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          elevation: 0,
        ),
      ),
    );
  }
}

class _ProductDetailsCard extends StatelessWidget {
  const _ProductDetailsCard({
    required this.order,
    required this.currentUserName,
    required this.onCancelPressed,
    required this.onProductPressed,
  });

  final OrderDetailModel order;
  final String currentUserName;
  final Future<void> Function(OrderDetailProductModel product) onCancelPressed;
  final ValueChanged<OrderDetailProductModel> onProductPressed;

  @override
  Widget build(BuildContext context) {
    final products = order.products;
    return Column(
      children: [
        Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xffE5E7EB)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Items',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 6),
              if (products.isEmpty)
                const Text('No products available')
              else
                Column(
                  children: [
                    for (var index = 0; index < products.length; index++) ...[
                      _ProductLineItem(
                        product: products[index],
                        canReview: _isDeliveredStatus(order.orderStatus) ||
                            _isDeliveredStatus(products[index].orderStatus),
                        currentUserName: currentUserName,
                        canTrackProduct:
                            !order.trackOrder && products[index].trackProduct,
                        onCancelPressed: () => onCancelPressed(products[index]),
                        onProductPressed: () =>
                            onProductPressed(products[index]),
                        onTrackPressed: () {
                          Navigator.of(context).pushNamed(
                            '/order/track',
                            arguments: {
                              'tracking_type': 'product',
                              'order_detail_id': products[index].orderDetailId,
                              'product_name': products[index].productName,
                            },
                          );
                        },
                      ),
                      if (_canCancelOrderProduct(products[index]))
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: _WideCancelOrderButton(
                            onPressed: () => onCancelPressed(products[index]),
                          ),
                        ),
                      if (index != products.length - 1)
                        Divider(color: Colors.grey.shade200, height: 16),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProductLineItem extends StatelessWidget {
  const _ProductLineItem({
    required this.product,
    required this.canReview,
    required this.currentUserName,
    required this.canTrackProduct,
    required this.onCancelPressed,
    required this.onProductPressed,
    required this.onTrackPressed,
  });

  final OrderDetailProductModel product;
  final bool canReview;
  final String currentUserName;
  final bool canTrackProduct;
  final VoidCallback onCancelPressed;
  final VoidCallback onProductPressed;
  final VoidCallback onTrackPressed;

  bool get _isCancelled {
    final status = product.orderStatus.trim().toLowerCase();
    return status == 'cancelled' || status == 'canceled';
  }

  bool get _canCancel {
    return _canCancelOrderProduct(product);
  }

  bool get _canTrackProduct =>
      canTrackProduct &&
      product.orderDetailId != null &&
      product.orderDetailId! > 0 &&
      !_isCancelled &&
      !_isDeliveredStatus(product.orderStatus);

  @override
  Widget build(BuildContext context) {
    final statusLabel = product.orderStatus.trim().isEmpty
        ? 'Processing'
        : _cleanOrderSummaryText(product.orderStatus.trim());
    final deliveredDate = product.deliveredDate?.trim() ?? '';
    final deliveryTime = product.deliveryTime?.trim() ?? '';
    final cancelReason = _cleanOrderSummaryText(
      product.cancelReason?.trim() ?? '',
    );
    final productName = _cleanOrderSummaryText(product.productName);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (deliveryTime.isNotEmpty) ...[
          Text(
            'Expected Delivery time: $deliveryTime',
            style: TextStyle(
              color: Colors.grey.shade800,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
        ],
        InkWell(
          onTap: product.productId > 0 ? onProductPressed : null,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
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
                            productName.isEmpty ? 'Item' : productName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              height: 1.18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (_productVariantLabel(product).isNotEmpty)
                            Text(
                              _productVariantLabel(product),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _QtyMetaText(quantity: product.quantity),
                          _PriceMetaText(
                            label: 'Unit price',
                            value: product.unitPrice,
                          ),
                          _PriceMetaText(
                            label: 'Total price',
                            value: product.totalPrice,
                            emphasize: true,
                          ),
                          const SizedBox(height: 6),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: _StatusChip(label: statusLabel),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        _OrderItemActionRow(
          deliveredDate: deliveredDate,
          cancelReason: cancelReason,
          canCancel: _canCancel,
          showCancel: false,
          canTrack: _canTrackProduct,
          onCancelPressed: onCancelPressed,
          onTrackPressed: onTrackPressed,
        ),
        if (canReview && product.productId > 0) ...[
          const SizedBox(height: 6),
          _OrderReviewComposer(
            productId: product.productId,
            productName:
                productName.isEmpty ? product.productName : productName,
            currentUserName: currentUserName,
          ),
        ],
      ],
    );
  }
}

bool _canCancelOrderProduct(OrderDetailProductModel product) {
  final status = product.orderStatus.trim().toLowerCase();
  return product.orderDetailId != null &&
      product.orderDetailId! > 0 &&
      status.isNotEmpty &&
      status != 'delivered' &&
      status != 'cancelled' &&
      status != 'canceled';
}

class _WideCancelOrderButton extends StatelessWidget {
  const _WideCancelOrderButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.close_rounded, size: 16),
        label: const Text('Cancel Order'),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(40),
          tapTargetSize: MaterialTapTargetSize.padded,
          foregroundColor: Colors.red.shade700,
          side: BorderSide(color: Colors.red.shade200),
          backgroundColor: const Color(0xffFFF7F7),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }
}

class _PriceMetaText extends StatelessWidget {
  const _PriceMetaText({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final textColor = emphasize ? Colors.black : Colors.grey.shade800;

    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primaryGreenColor.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.currency_rupee_rounded,
              size: 11,
              color: AppColors.primaryGreenColor,
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              '$label: ₹$value',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: textColor,
                fontSize: 12,
                fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QtyMetaText extends StatelessWidget {
  const _QtyMetaText({required this.quantity});

  final int quantity;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 18,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.primaryColor.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.sell_outlined,
            size: 11,
            color: AppColors.primaryColor,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          'Qty: $quantity',
          style: TextStyle(
            color: Colors.grey.shade800,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _OrderItemActionRow extends StatelessWidget {
  const _OrderItemActionRow({
    required this.deliveredDate,
    required this.cancelReason,
    required this.canCancel,
    required this.showCancel,
    required this.canTrack,
    required this.onCancelPressed,
    required this.onTrackPressed,
  });

  final String deliveredDate;
  final String cancelReason;
  final bool canCancel;
  final bool showCancel;
  final bool canTrack;
  final VoidCallback onCancelPressed;
  final VoidCallback onTrackPressed;

  @override
  Widget build(BuildContext context) {
    if (deliveredDate.isEmpty &&
        cancelReason.isEmpty &&
        !canTrack &&
        !showCancel) {
      return const SizedBox.shrink();
    }

    final actions = [
      if (showCancel)
        _CompactOrderButton(
          label: 'Cancel Order',
          icon: Icons.close_rounded,
          onPressed: canCancel ? onCancelPressed : null,
          foregroundColor: Colors.red.shade700,
          backgroundColor: const Color(0xffFFF1F2),
          borderColor: Colors.red.shade100,
        ),
      if (canTrack)
        _CompactOrderButton(
          label: 'Track',
          icon: Icons.near_me_outlined,
          onPressed: onTrackPressed,
          foregroundColor: AppColors.primaryGreenColor,
          backgroundColor: const Color(0xffECFDF3),
          borderColor: AppColors.primaryGreenColor.withValues(alpha: 0.22),
        ),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xffF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xffEEF2F7)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 330;
          final details = Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (deliveredDate.isNotEmpty)
                _DateChip(label: 'Delivered on $deliveredDate'),
              if (cancelReason.isNotEmpty) _ReasonChip(label: cancelReason),
            ],
          );
          final actionButtons = Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: actions,
          );

          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                details,
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: actionButtons,
                  ),
                ],
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: details),
              if (actions.isNotEmpty) ...[
                const SizedBox(width: 10),
                actionButtons,
              ],
            ],
          );
        },
      ),
    );
  }
}

class _CompactOrderButton extends StatelessWidget {
  const _CompactOrderButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    required this.foregroundColor,
    required this.backgroundColor,
    required this.borderColor,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final Color foregroundColor;
  final Color backgroundColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 16),
      label: Text(label),
      style: TextButton.styleFrom(
        foregroundColor: foregroundColor,
        disabledForegroundColor: Colors.grey.shade400,
        backgroundColor:
            onPressed == null ? Colors.grey.withValues(alpha: 0.08) : backgroundColor,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        minimumSize: const Size(0, 36),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: onPressed == null ? Colors.grey.shade300 : borderColor,
          ),
        ),
      ),
    );
  }
}

Color _statusColor(String status) {
  final normalized = _normalizedOrderStatus(status);
  if (normalized.contains('cancel')) return const Color(0xFFC62828);
  if (normalized.contains('deliver') && !normalized.contains('out for')) {
    return const Color(0xFF238636);
  }
  if (normalized.contains('out for delivery') ||
      normalized.contains('dispatch') ||
      normalized.contains('ship')) {
    return const Color(0xFFE66A00);
  }
  if (normalized.contains('process') || normalized.contains('pack')) {
    return const Color(0xFF7E57C2);
  }
  if (normalized.contains('confirm') || normalized.contains('accept')) {
    return const Color(0xFF2563EB);
  }
  if (normalized.contains('pending') || normalized.contains('placed')) {
    return const Color(0xFFD97706);
  }
  return const Color(0xFF546E7A);
}

IconData _statusIcon(String status) {
  final normalized = _normalizedOrderStatus(status);
  if (normalized.contains('cancel')) return Icons.cancel_outlined;
  if (normalized.contains('deliver') && !normalized.contains('out for')) {
    return Icons.check_circle_outline_rounded;
  }
  if (normalized.contains('out for delivery') ||
      normalized.contains('dispatch') ||
      normalized.contains('ship')) {
    return Icons.delivery_dining_outlined;
  }
  if (normalized.contains('process') || normalized.contains('pack')) {
    return Icons.inventory_2_outlined;
  }
  if (normalized.contains('confirm') || normalized.contains('accept')) {
    return Icons.verified_outlined;
  }
  if (normalized.contains('pending') || normalized.contains('placed')) {
    return Icons.schedule_rounded;
  }
  return Icons.info_outline_rounded;
}

String _normalizedOrderStatus(String status) {
  return status
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[_-]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ');
}

bool _isDeliveredStatus(String status) {
  final normalized =
      status.trim().toLowerCase().replaceAll(RegExp(r'[_-]+'), ' ');
  return normalized.split(' ').contains('delivered');
}

bool _isOrderFullyDelivered(OrderDetailModel order) {
  final products = order.products
      .where((product) => product.productName.trim().isNotEmpty)
      .toList();
  if (products.isEmpty) return _isDeliveredStatus(order.orderStatus);

  return products.every((product) => _isDeliveredStatus(product.orderStatus));
}

String _invoiceFileName(OrderDetailModel order) {
  final orderNo =
      order.orderNo.trim().replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
  final suffix = orderNo.isEmpty ? order.orderId.toString() : orderNo;
  return 'invoice_$suffix.pdf';
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
  });

  final String label;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(label);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_statusIcon(label), size: 15, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 12,
                height: 1.1,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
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
      side: BorderSide(color: const Color(0xffFBBF24).withValues(alpha: 0.35)),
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
      await _productApiService.invalidateProductDetail(widget.productId);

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
      await _productApiService.invalidateProductDetail(widget.productId);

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
      await _productApiService.invalidateProductDetail(widget.productId);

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
                  color: AppColors.primaryGreenColor.withValues(alpha: 0.8),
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
                  ? const AppInlineLoader(size: 18)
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
    final reviewText = _cleanOrderSummaryText(review.review);
    final shouldShowReviewText = reviewText.isNotEmpty;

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
              const Expanded(
                child: Text(
                  'Your review',
                  style: TextStyle(fontWeight: FontWeight.w700),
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
                const AppInlineLoader(size: 12),
              ],
            ],
          ),
          if (shouldShowReviewText) ...[
            const SizedBox(height: 8),
            Text(reviewText),
          ],
        ],
      ),
    );
  }
}

String _cleanOrderSummaryText(String value) {
  return value
      .replaceAll(
        RegExp(
          r'\b(i\s+already\s+bought|already\s+bought)\b',
          caseSensitive: false,
        ),
        '',
      )
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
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
        height: 64,
        width: 64,
        color: AppColors.greyWhiteColor,
        child: const Icon(Icons.image_not_supported_outlined),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(
        url,
        height: 64,
        width: 64,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            height: 64,
            width: 64,
            color: AppColors.greyWhiteColor,
            child: const Icon(Icons.image_not_supported_outlined),
          );
        },
      ),
    );
  }
}

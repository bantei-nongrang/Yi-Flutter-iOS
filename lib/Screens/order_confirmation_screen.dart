import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yi_app/Models/order_confirmation_arguments.dart';
import 'package:yi_app/Models/order_detail_model.dart';
import 'package:yi_app/Models/user_address.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/order_api_service.dart';
import 'package:yi_app/UI/Widgets/Atoms/app_loading.dart';
import 'package:yi_app/Utils/laravel_image_url.dart';
import 'package:yi_app/app_colors.dart';

class OrderConfirmationScreen extends StatefulWidget {
  const OrderConfirmationScreen({
    super.key,
    this.arguments,
  });

  final Object? arguments;

  @override
  State<OrderConfirmationScreen> createState() =>
      _OrderConfirmationScreenState();
}

class _OrderConfirmationScreenState extends State<OrderConfirmationScreen> {
  final AuthTokenStorage _authTokenStorage = AuthTokenStorage();
  final OrderApiService _orderApiService = OrderApiService();

  OrderConfirmationArguments? get _args {
    final arguments = widget.arguments;
    return arguments is OrderConfirmationArguments ? arguments : null;
  }

  OrderDetailModel? _orderDetail;
  bool _isLoadingOrder = false;

  @override
  void initState() {
    super.initState();
    _loadOrderDetailIfNeeded();
  }

  Future<void> _loadOrderDetailIfNeeded() async {
    final orderId = _args?.orderId;
    if (orderId == null) return;

    setState(() {
      _isLoadingOrder = true;
    });

    try {
      final token = await _authTokenStorage.readSanctumToken();
      if (token == null || token.isEmpty) return;

      final order = await _orderApiService.fetchOrderDetail(
        sanctumToken: token,
        orderDetailId: orderId,
      );

      if (!mounted) return;
      setState(() {
        _orderDetail = order;
      });
    } on DioException {
      // Keep checkout details if the order lookup fails.
    } catch (_) {
      // Keep checkout details if the order lookup fails.
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingOrder = false;
        });
      }
    }
  }

  void _continueShopping() {
    Navigator.of(context).pushNamedAndRemoveUntil(
      '/home',
      (Route<dynamic> route) => false,
    );
  }

  void _manageOrder() {
    final orderId = _orderDetail?.orderId ?? _args?.orderId;
    if (orderId != null) {
      Navigator.of(context).pushNamed(
        '/order',
        arguments: {'order_id': orderId},
      );
      return;
    }

    Navigator.of(context).pushNamed('/orders');
  }

  String get _orderNo {
    final fromOrder = _orderDetail?.orderNo.trim() ?? '';
    if (fromOrder.isNotEmpty) return fromOrder;
    return _args?.orderNo?.trim() ?? '';
  }

  String get _deliveryByLabel {
    final fromOrder = _orderDetail?.deliveryTime.trim() ?? '';
    if (fromOrder.isNotEmpty) return fromOrder;

    final fromArgs = _args?.deliveryTime?.trim() ?? '';
    if (fromArgs.isNotEmpty) return fromArgs;

    final productDelivery = _orderDetail?.product.deliveryTime?.trim() ?? '';
    if (productDelivery.isNotEmpty) return productDelivery;

    return _fallbackDeliveryBy();
  }

  String _fallbackDeliveryBy() {
    final date = DateTime.now().add(const Duration(days: 3));
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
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
    return '${weekdays[date.weekday - 1]}, ${date.day} ${months[date.month - 1]}';
  }

  UserAddress? get _address => _args?.address;

  String get _addressName {
    final fromOrder = _orderDetail?.address.fullName.trim() ?? '';
    if (fromOrder.isNotEmpty) return fromOrder;
    return _address?.fullName.trim() ?? '';
  }

  String get _addressLines {
    final orderAddress = _orderDetail?.address;
    if (orderAddress != null) {
      final parts = [
        orderAddress.addressLine1,
        orderAddress.addressLine2,
        orderAddress.locality,
        orderAddress.district,
        orderAddress.pinCode,
      ].where((part) => part.trim().isNotEmpty).toList();
      if (parts.isNotEmpty) return parts.join(', ');
    }
    return _address?.summary ?? '';
  }

  String get _phoneNumber {
    final fromOrder = _orderDetail?.address.mobileNumber.trim() ?? '';
    if (fromOrder.isNotEmpty) return fromOrder;
    return _address?.phoneNumber.trim() ?? '';
  }

  List<String> get _productImages {
    final fromOrder = _orderDetail?.products
            .map((product) => resolveLaravelImageUrl(product.productImage))
            .whereType<String>()
            .where((url) => url.isNotEmpty)
            .toList() ??
        const <String>[];
    if (fromOrder.isNotEmpty) return fromOrder;
    return _args?.productImageUrls ?? const [];
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _continueShopping();
      },
      child: Scaffold(
        backgroundColor: AppColors.greyWhiteColor,
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          elevation: 0,
          scrolledUnderElevation: 0,
          automaticallyImplyLeading: false,
          actions: [
            IconButton(
              onPressed: _continueShopping,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  const SizedBox(height: 12),
                  const Center(
                    child: CircleAvatar(
                      radius: 34,
                      backgroundColor: Color(0xFFE8F5E9),
                      child: Icon(
                        Icons.check_circle,
                        color: Color(0xFF2E7D32),
                        size: 56,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Thanks for shopping with us!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (_orderNo.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Order $_orderNo',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Center(
                    child: OutlinedButton(
                      onPressed: _manageOrder,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.black,
                        side: const BorderSide(color: Colors.black54),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 10,
                        ),
                      ),
                      child: const Text(
                        'Manage Order',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  _DeliveryCard(
                    deliveryBy: _deliveryByLabel,
                    addressName: _addressName,
                    addressLines: _addressLines,
                    phoneNumber: _phoneNumber,
                    productImageUrls: _productImages,
                    itemCount: _orderDetail?.products.fold<int>(
                          0,
                          (sum, item) => sum + item.quantity,
                        ) ??
                        _args?.itemCount ??
                        0,
                    isLoading: _isLoadingOrder,
                  ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Container(
                width: double.infinity,
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: ElevatedButton(
                  onPressed: _continueShopping,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryGreenColor,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: const Text(
                    'Continue Shopping',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeliveryCard extends StatelessWidget {
  const _DeliveryCard({
    required this.deliveryBy,
    required this.addressName,
    required this.addressLines,
    required this.phoneNumber,
    required this.productImageUrls,
    required this.itemCount,
    required this.isLoading,
  });

  final String deliveryBy;
  final String addressName;
  final String addressLines;
  final String phoneNumber;
  final List<String> productImageUrls;
  final int itemCount;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Delivery by $deliveryBy',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          if (itemCount > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                '$itemCount item${itemCount == 1 ? '' : 's'}',
                style: TextStyle(color: Colors.grey.shade700),
              ),
            ),
          if (isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: AppInlineLoader(size: 22)),
            )
          else if (productImageUrls.isNotEmpty)
            SizedBox(
              height: 72,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: productImageUrls.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  return _ProductThumb(imageUrl: productImageUrls[index]);
                },
              ),
            ),
          const SizedBox(height: 18),
          const Text(
            'Delivery Address',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          if (addressName.isNotEmpty)
            Text(
              addressName,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          if (addressLines.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              addressLines,
              style: TextStyle(
                color: Colors.grey.shade800,
                height: 1.35,
              ),
            ),
          ],
          if (phoneNumber.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Phone: $phoneNumber',
              style: TextStyle(color: Colors.grey.shade800),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProductThumb extends StatelessWidget {
  const _ProductThumb({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 72,
      height: 72,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Image.network(
        imageUrl,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) {
          return const Icon(
            Icons.image_not_supported_outlined,
            color: Colors.grey,
          );
        },
      ),
    );
  }
}

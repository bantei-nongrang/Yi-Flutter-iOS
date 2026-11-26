import 'dart:async';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yi_app/UI/Widgets/Atoms/delivery_area_notice.dart';
import 'package:lottie/lottie.dart';
import 'package:provider/provider.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:yi_app/Models/cart_checkout_arguments.dart';
import 'package:yi_app/Models/cart_summary_model.dart';
import 'package:yi_app/Models/order_confirmation_arguments.dart';
import 'package:yi_app/Models/user_address.dart';
import 'package:yi_app/Providers/cart_provider.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/cart_api_service.dart';
import 'package:yi_app/Services/order_api_service.dart';
import 'package:yi_app/UI/Widgets/Atoms/app_loading.dart';
import 'package:yi_app/app_colors.dart';

import '../UI/Widgets/Organisms/card_cart_prices_detail.dart';

enum _PaymentMode { razorpay, cod }

class CartPaymentScreen extends StatefulWidget {
  const CartPaymentScreen({
    super.key,
    required this.arguments,
  });

  final CartCheckoutArguments arguments;

  @override
  State<CartPaymentScreen> createState() => _CartPaymentScreenState();
}

class _CartPaymentScreenState extends State<CartPaymentScreen> {
  final AuthTokenStorage _authTokenStorage = AuthTokenStorage();
  final CartApiService _cartApiService = CartApiService();
  final OrderApiService _orderApiService = OrderApiService();
  late final Razorpay _razorpay;

  bool _isLoading = true;
  bool _isPlacingOrder = false;
  bool _showOrderAnimation = false;
  DateTime? _orderAnimationStartedAt;
  String? _errorMessage;
  CartSummaryModel? _summary;
  _PaymentMode _paymentMode = _PaymentMode.cod;
  int? _paymentId;
  String? _gatewayOrderId;
  Completer<void>? _paymentCompleter;
  bool _razorpayFailureHandled = false;

  UserAddress get _address => widget.arguments.address;

  @override
  void initState() {
    super.initState();
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
    _summary = widget.arguments.summary;
    _loadSummaryIfNeeded();
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  Future<void> _loadSummaryIfNeeded() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final token = await _authTokenStorage.readSanctumToken();
      if (token == null || token.isEmpty) {
        throw StateError('Please login to view cart.');
      }

      final summary = await _cartApiService.fetchSummary(
        sanctumToken: token,
        addressBookId: _address.id,
      );

      if (!mounted) return;
      setState(() {
        _summary = summary;
      });
    } on DioException catch (exception) {
      if (!mounted) return;
      final message = exception.response?.data is Map
          ? exception.response?.data['message']?.toString()
          : null;
      final statusCode = exception.response?.statusCode;
      setState(() {
        _errorMessage = statusCode == 401 || statusCode == 403
            ? 'Session expired. Please login again.'
            : message ?? 'Could not load payment details.';
      });
    } catch (exception) {
      if (!mounted) return;
      setState(() {
        _errorMessage = exception.toString().replaceFirst('Bad state: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _placeOrder() async {
    final token = await _authTokenStorage.readSanctumToken();
    final addressBookId = _address.id;
    final summary = _summary;
    final charges = summary?.summary;
    final hasOutOfStockItems =
        summary?.items.any((item) => item.stock != null && item.stock! <= 0) ??
            false;
    if (token == null ||
        token.isEmpty ||
        addressBookId == null ||
        summary == null ||
        summary.items.isEmpty ||
        charges == null ||
        hasOutOfStockItems ||
        !summary.canDeliver ||
        _isLoading ||
        _errorMessage != null ||
        _isPlacingOrder) {
      return;
    }

    setState(() {
      _isPlacingOrder = true;
    });
    if (_paymentMode == _PaymentMode.cod) {
      _startOrderAnimation();
    }

    try {
      final paymentResponse = await _orderApiService.createPayment(
        sanctumToken: token,
        paymentMethod: _paymentMode == _PaymentMode.cod ? 'cod' : 'razorpay',
      );

      final paymentData = paymentResponse.data;
      if (_paymentMode == _PaymentMode.cod) {
        final orderId = _extractOrderId(paymentData);
        final orderNo = _extractOrderNo(paymentData);
        _paymentId = _extractPaymentId(paymentData);
        final hasCreatedOrder = orderId != null || orderNo != null;
        if (paymentData is Map &&
            paymentData['success'] == false &&
            !hasCreatedOrder) {
          throw StateError(
            paymentData['message']?.toString() ?? 'Could not create payment.',
          );
        }
        debugPrint('COD order created: $orderId');

        await _goToOrderConfirmation(orderId: orderId, orderNo: orderNo);
        return;
      }

      if (paymentData is Map && paymentData['success'] == false) {
        throw StateError(
          paymentData['message']?.toString() ?? 'Could not create payment.',
        );
      }

      _paymentId = _extractPaymentId(paymentData);
      if (_paymentId == null) {
        throw StateError('Could not read payment id from Laravel response.');
      }

      final gatewayOrderId = paymentData is Map
          ? paymentData['razorpay_order_id']?.toString()
          : null;
      final gatewayKey =
          paymentData is Map ? paymentData['key']?.toString() : null;
      final amount = paymentData is Map
          ? _resolveCheckoutAmount(
              paymentData['amount'],
              charges.grandTotal,
            )
          : _resolveCheckoutAmount(null, charges.grandTotal);

      if (gatewayOrderId == null ||
          gatewayOrderId.isEmpty ||
          gatewayKey == null ||
          gatewayKey.isEmpty) {
        await _notifyPaymentFailure(
          reason: 'Razorpay checkout data is missing.',
        );
        throw StateError('Razorpay checkout data is missing.');
      }

      _gatewayOrderId = gatewayOrderId;
      _razorpayFailureHandled = false;

      await _openRazorpayCheckout(
        key: gatewayKey,
        orderId: gatewayOrderId,
        amount: amount,
      );

      if (_paymentCompleter != null) {
        await _paymentCompleter!.future;
      }
    } on DioException catch (exception) {
      if (!mounted) return;
      if (_paymentMode == _PaymentMode.cod) {
        final responseData = exception.response?.data;
        final orderId = _extractOrderId(responseData);
        final orderNo = _extractOrderNo(responseData);
        if (orderId != null || orderNo != null) {
          await _goToOrderConfirmation(orderId: orderId, orderNo: orderNo);
          return;
        }
      }
      _stopOrderAnimation();
      final message = _apiErrorMessage(exception.response?.data);
      final statusCode = exception.response?.statusCode;
      _showMessage(
        statusCode == 401 || statusCode == 403
            ? 'Session expired. Please login again.'
            : message ?? 'Could not place order.',
      );
    } catch (exception) {
      if (!mounted || _razorpayFailureHandled) return;
      _stopOrderAnimation();
      _showMessage(
        exception.toString().replaceFirst('Bad state: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isPlacingOrder = false;
        });
      }
      _paymentCompleter = null;
    }
  }

  int? _extractPaymentId(dynamic responseData) {
    if (responseData is Map) {
      final direct = responseData['payment_id'] ?? responseData['id'];
      if (direct is int) return direct;
      if (direct != null) return int.tryParse(direct.toString());
    }
    return null;
  }

  int _resolveCheckoutAmount(dynamic apiAmount, double grandTotal) {
    if (apiAmount is int) return apiAmount;
    if (apiAmount is double) return apiAmount.round();
    final parsed = int.tryParse(apiAmount?.toString() ?? '');
    if (parsed != null) return parsed;
    return (grandTotal * 100).round();
  }

  Future<void> _openRazorpayCheckout({
    required String key,
    required String orderId,
    required int amount,
  }) async {
    _paymentCompleter = Completer<void>();

    final options = <String, dynamic>{
      'key': key,
      'amount': amount,
      'currency': 'INR',
      'order_id': orderId,
      'name': 'YÏ',
      'description': 'Order payment',
      'prefill': {
        'contact': _address.phoneNumber,
        'name': _address.fullName,
      },
      'theme': {
        'color': '#2E7D32',
      },
    };

    try {
      _razorpay.open(options);
    } catch (exception) {
      unawaited(
        _notifyPaymentFailure(
          reason: 'Could not open Razorpay checkout.',
        ),
      );
      _paymentCompleter?.completeError(exception);
      rethrow;
    }
  }

  Future<String?> _notifyPaymentFailure({String? reason}) async {
    final token = await _authTokenStorage.readSanctumToken();
    final paymentId = _paymentId;
    if (token == null || token.isEmpty || paymentId == null) {
      return null;
    }

    try {
      final response = await _orderApiService.failPayment(
        sanctumToken: token,
        paymentId: paymentId,
        reason: reason,
      );
      return _apiErrorMessage(response.data);
    } on DioException catch (exception) {
      return _apiErrorMessage(exception.response?.data);
    } catch (_) {
      return null;
    }
  }

  String? _sanitizeRazorpayField(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null ||
        trimmed.isEmpty ||
        trimmed.toLowerCase() == 'undefined' ||
        trimmed.toLowerCase() == 'null') {
      return null;
    }
    return trimmed;
  }

  String _razorpayFailureReason(PaymentFailureResponse response) {
    final code = _sanitizeRazorpayField(response.code?.toString());
    final message = _sanitizeRazorpayField(response.message?.toString());
    if (code != null && message != null) {
      return '[$code] $message';
    }
    return message ?? code ?? 'Payment cancelled by user.';
  }

  Future<void> _handlePaymentSuccess(PaymentSuccessResponse response) async {
    _startOrderAnimation();

    final token = await _authTokenStorage.readSanctumToken();
    final paymentId = _paymentId;
    if (token == null || token.isEmpty || paymentId == null) {
      await _goToOrderConfirmation();
      if (_paymentCompleter != null && !_paymentCompleter!.isCompleted) {
        _paymentCompleter!.complete();
      }
      return;
    }

    try {
      final verifyResponse = await _orderApiService.verifyPayment(
        sanctumToken: token,
        paymentId: paymentId,
        razorpayPaymentId: response.paymentId ?? '',
        razorpayOrderId: response.orderId ?? _gatewayOrderId ?? '',
        razorpaySignature: response.signature ?? '',
      );

      await _goToOrderConfirmation(
        orderId: _extractOrderId(verifyResponse.data),
        orderNo: _extractOrderNo(verifyResponse.data),
      );
      if (_paymentCompleter != null && !_paymentCompleter!.isCompleted) {
        _paymentCompleter!.complete();
      }
    } on DioException catch (exception) {
      await _goToOrderConfirmation(
        orderId: _extractOrderId(exception.response?.data),
        orderNo: _extractOrderNo(exception.response?.data),
      );
      if (_paymentCompleter != null && !_paymentCompleter!.isCompleted) {
        _paymentCompleter!.complete();
      }
    } catch (_) {
      await _goToOrderConfirmation();
      if (_paymentCompleter != null && !_paymentCompleter!.isCompleted) {
        _paymentCompleter!.complete();
      }
    }
  }

  Future<void> _handlePaymentError(PaymentFailureResponse response) async {
    _razorpayFailureHandled = true;
    final reason = _razorpayFailureReason(response);
    final backendMessage = await _notifyPaymentFailure(reason: reason);
    final displayMessage = backendMessage ?? reason;

    if (mounted) {
      _showMessage(displayMessage);
    }
    if (_paymentCompleter != null && !_paymentCompleter!.isCompleted) {
      _paymentCompleter!.completeError(
        StateError(displayMessage),
      );
    }
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    if (mounted) {
      _showMessage('${response.walletName} selected.');
    }
  }

  void _startOrderAnimation() {
    if (_showOrderAnimation) return;
    _orderAnimationStartedAt = DateTime.now();
    setState(() {
      _showOrderAnimation = true;
    });
  }

  void _stopOrderAnimation() {
    if (!_showOrderAnimation) return;
    _orderAnimationStartedAt = null;
    setState(() {
      _showOrderAnimation = false;
    });
  }

  Future<void> _goToOrderConfirmation({int? orderId, String? orderNo}) async {
    if (!mounted) return;
    _startOrderAnimation();

    final startedAt = _orderAnimationStartedAt;
    final elapsed = startedAt == null
        ? Duration.zero
        : DateTime.now().difference(startedAt);
    final remaining = const Duration(milliseconds: 2800) - elapsed;
    if (remaining > Duration.zero) {
      await Future<void>.delayed(remaining);
    }
    if (!mounted) return;

    context.read<CartProvider>().clear();
    final summary = _summary;
    Navigator.of(context).pushNamedAndRemoveUntil(
      '/order/confirm',
      (Route<dynamic> route) => false,
      arguments: OrderConfirmationArguments(
        orderId: orderId,
        orderNo: orderNo,
        address: _address,
        productImageUrls: summary?.items
                .map((item) => item.imageUrl)
                .whereType<String>()
                .where((url) => url.isNotEmpty)
                .toList() ??
            const [],
        itemCount: summary?.totalItems ?? 0,
      ),
    );
  }

  int? _extractOrderId(dynamic responseData) {
    if (responseData is! Map) return null;

    for (final key in const ['order_id', 'orderId', 'id']) {
      final parsed = _parseId(responseData[key]);
      if (parsed != null) return parsed;
    }

    for (final nestedKey in const ['data', 'order', 'payload']) {
      final nested = responseData[nestedKey];
      if (nested is! Map) continue;
      for (final key in const ['order_id', 'orderId', 'id']) {
        final parsed = _parseId(nested[key]);
        if (parsed != null) return parsed;
      }
    }

    return null;
  }

  String? _extractOrderNo(dynamic responseData) {
    final raw = _firstNonNull(responseData, const [
      'order_no',
      'orderNo',
    ]);
    final value = raw?.toString().trim() ?? '';
    return value.isEmpty ? null : value;
  }

  int? _parseId(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '');
  }

  dynamic _firstNonNull(dynamic data, List<String> keys) {
    if (data is! Map) return null;

    for (final key in keys) {
      final value = data[key];
      if (value != null) return value;
    }

    for (final nestedKey in const ['data', 'order', 'payload']) {
      final nested = data[nestedKey];
      if (nested is Map) {
        final nestedValue = _firstNonNull(nested, keys);
        if (nestedValue != null) return nestedValue;
      }
    }

    return null;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String? _apiErrorMessage(dynamic responseData) {
    if (responseData is! Map) return null;

    final message = responseData['message']?.toString();
    final errors = responseData['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final firstError = errors.values.first;
      if (firstError is List && firstError.isNotEmpty) {
        return firstError.first.toString();
      }
      return firstError.toString();
    }

    return message;
  }

  String _formatCurrency(double amount) {
    final normalized = amount == amount.roundToDouble()
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(2);
    return '₹$normalized';
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    final cartItems = summary?.items ?? const <CartSummaryItemModel>[];
    final priceSummary = summary?.summary;
    final hasOutOfStockItems =
        cartItems.any((item) => item.stock != null && item.stock! <= 0);
    final showFooter = !_isLoading &&
        _errorMessage == null &&
        cartItems.isNotEmpty &&
        priceSummary != null;

    return Scaffold(
      backgroundColor: AppColors.greyWhiteColor,
      extendBodyBehindAppBar: _showOrderAnimation,
      appBar: _showOrderAnimation
          ? null
          : AppBar(
              title: const Text('Payment'),
            ),
      bottomNavigationBar: showFooter && !_showOrderAnimation
          ? _CartPaymentFooter(
              grandTotal: priceSummary.grandTotal,
              formatCurrency: _formatCurrency,
              onPlaceOrder: _placeOrder,
              isDisabled:
                  hasOutOfStockItems || _isPlacingOrder || !summary!.canDeliver,
              label: hasOutOfStockItems ? 'Out of stock' : 'Place Order',
            )
          : null,
      body: Stack(
        children: [
          SafeArea(
              top: false,
              child: RefreshIndicator(
                onRefresh: _loadSummaryIfNeeded,
                child: ListView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    _SelectedAddressSummary(address: _address),
                    if (_isLoading)
                      const CartSummaryLoading()
                    else if (_errorMessage != null)
                      _MessageCard(
                        message: _errorMessage!,
                        actionLabel: 'Retry',
                        onAction: _loadSummaryIfNeeded,
                      )
                    else if (summary == null ||
                        summary.items.isEmpty ||
                        summary.summary == null)
                      SizedBox(
                        height: MediaQuery.sizeOf(context).height * 0.65,
                        child: const Center(
                          child: _EmptyCartState(),
                        ),
                      )
                    else ...[
                      if (!summary.canDeliver)
                        DeliveryAreaNotice(
                          summary: priceSummary,
                          onChangeAddress: () => Navigator.of(context).pop(),
                        ),
                      CartPriceDetailWidget(
                        summary: summary.summary,
                        items: cartItems,
                      ),
                      if (hasOutOfStockItems)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: _MessageCard(
                            message: 'Some items are out of stock',
                          ),
                        ),
                      const SizedBox(height: 10),
                      _PaymentModeCard(
                        value: _paymentMode,
                        onChanged: (mode) {
                          if (mode == null) return;
                          setState(() {
                            _paymentMode = mode;
                          });
                        },
                      ),
                      if (showFooter) const SizedBox(height: 16),
                    ],
                  ],
                ),
              )),
          if (_showOrderAnimation) const _OrderPlacementOverlay(),
        ],
      ),
    );
  }
}

class _OrderPlacementOverlay extends StatelessWidget {
  const _OrderPlacementOverlay();

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.white,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Center(
              child: SizedBox(
                width: constraints.maxWidth * 1.8,
                height: constraints.maxHeight * 0.72,
                child: Lottie.asset(
                  'Assets/shopping.json',
                  repeat: true,
                  fit: BoxFit.contain,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CartPaymentFooter extends StatelessWidget {
  const _CartPaymentFooter({
    required this.grandTotal,
    required this.formatCurrency,
    required this.onPlaceOrder,
    required this.isDisabled,
    required this.label,
  });

  final double grandTotal;
  final String Function(double amount) formatCurrency;
  final VoidCallback onPlaceOrder;
  final bool isDisabled;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 8,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    formatCurrency(grandTotal),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Grand Total',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            ElevatedButton(
              onPressed: isDisabled ? null : onPlaceOrder,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF15803D),
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.grey.shade300,
                disabledForegroundColor: Colors.grey.shade600,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectedAddressSummary extends StatelessWidget {
  const _SelectedAddressSummary({required this.address});

  final UserAddress address;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          const Icon(Icons.home_filled, color: Colors.black),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Delivering to ${address.fullName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  address.summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentModeCard extends StatelessWidget {
  const _PaymentModeCard({
    required this.value,
    required this.onChanged,
  });

  final _PaymentMode value;
  final ValueChanged<_PaymentMode?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'Payment mode',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          RadioListTile<_PaymentMode>(
            value: _PaymentMode.razorpay,
            groupValue: value,
            onChanged: onChanged,
            controlAffinity: ListTileControlAffinity.trailing,
            title: const Row(
              children: [
                Icon(
                  Icons.account_balance_wallet_outlined,
                  color: AppColors.primaryGreenColor,
                ),
                SizedBox(width: 10),
                Text('Online Payment'),
              ],
            ),
            subtitle: const Text('Pay using card, UPI, or wallet'),
          ),
          RadioListTile<_PaymentMode>(
            value: _PaymentMode.cod,
            groupValue: value,
            onChanged: onChanged,
            controlAffinity: ListTileControlAffinity.trailing,
            title: const Row(
              children: [
                Icon(
                  Icons.local_shipping_outlined,
                  color: AppColors.primaryGreenColor,
                ),
                SizedBox(width: 10),
                Text('Cash on Delivery'),
              ],
            ),
            subtitle: const Text('Pay when your order arrives'),
          ),
        ],
      ),
    );
  }
}

class _EmptyCartState extends StatelessWidget {
  const _EmptyCartState();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.shopping_bag_outlined,
          size: 84,
          color: AppColors.primaryGreenColor,
        ),
        const SizedBox(height: 18),
        const Text(
          'Basket is Empty',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'The items you add will be shown here',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.center,
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

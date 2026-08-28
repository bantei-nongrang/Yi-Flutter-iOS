import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:yi_app/Models/cart_checkout_arguments.dart';
import 'package:yi_app/Models/cart_summary_model.dart';
import 'package:yi_app/Models/user_address.dart';
import 'package:yi_app/Providers/cart_provider.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/cart_api_service.dart';
import 'package:yi_app/Services/order_api_service.dart';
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
  String? _errorMessage;
  CartSummaryModel? _summary;
  _PaymentMode _paymentMode = _PaymentMode.cod;
  int? _paymentId;
  String? _gatewayOrderId;
  Completer<void>? _paymentCompleter;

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
    if (_summary != null) {
      setState(() {
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final token = await _authTokenStorage.readSanctumToken();
      if (token == null || token.isEmpty) {
        throw StateError('Please login to view cart.');
      }
      final addressBookId = _address.id;
      if (addressBookId == null) {
        throw StateError('Selected address is missing an id.');
      }

      final summary = await _cartApiService.fetchSummary(
        sanctumToken: token,
        addressBookId: addressBookId,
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
    final hasOutOfStockItems =
        summary?.items.any((item) => item.stock != null && item.stock! <= 0) ??
            false;
    if (token == null ||
        token.isEmpty ||
        addressBookId == null ||
        summary == null ||
        summary.items.isEmpty ||
        hasOutOfStockItems ||
        _isPlacingOrder) {
      return;
    }

    setState(() {
      _isPlacingOrder = true;
    });

    try {
      final orderResponse = await _orderApiService.placeOrder(
        sanctumToken: token,
        addressBookId: addressBookId,
      );
      final orderId = _extractOrderId(orderResponse.data);
      if (orderId == null) {
        throw StateError('Could not read order id from Laravel response.');
      }

      final paymentResponse = await _orderApiService.createPayment(
        sanctumToken: token,
        orderId: orderId,
        paymentMethod: _paymentMode == _PaymentMode.cod ? 'cod' : 'razorpay',
      );

      final paymentData = paymentResponse.data;
      _paymentId = _extractPaymentId(paymentData);
      if (_paymentMode == _PaymentMode.cod) {
        debugPrint('COD payment created: $_paymentId for order $orderId');

        if (!mounted) return;
        context.read<CartProvider>().clear();
        Navigator.of(context).pushNamedAndRemoveUntil(
          '/order/confirm',
          (Route<dynamic> route) => route.isFirst,
        );
        return;
      }

      final gatewayOrderId = paymentData is Map
          ? paymentData['razorpay_order_id']?.toString()
          : null;
      final gatewayKey =
          paymentData is Map ? paymentData['key']?.toString() : null;
      final amount = paymentData is Map
          ? _parseAmount(paymentData['amount'] ?? summary.summary.grandTotal)
          : _parseAmount(summary.summary.grandTotal);

      if (gatewayOrderId == null ||
          gatewayOrderId.isEmpty ||
          gatewayKey == null ||
          gatewayKey.isEmpty) {
        throw StateError('Razorpay checkout data is missing.');
      }

      _gatewayOrderId = gatewayOrderId;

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
      final message = _apiErrorMessage(exception.response?.data);
      final statusCode = exception.response?.statusCode;
      _showMessage(
        statusCode == 401 || statusCode == 403
            ? 'Session expired. Please login again.'
            : message ?? 'Could not place order.',
      );
    } catch (exception) {
      if (!mounted) return;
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

  int _parseAmount(dynamic amountValue) {
    if (amountValue is int) return amountValue * 100;
    if (amountValue is double) return (amountValue * 100).round();
    final parsed = double.tryParse(amountValue?.toString() ?? '');
    if (parsed == null) return 0;
    return (parsed * 100).round();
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
      _paymentCompleter?.completeError(exception);
      rethrow;
    }
  }

  Future<void> _handlePaymentSuccess(PaymentSuccessResponse response) async {
    final token = await _authTokenStorage.readSanctumToken();
    final paymentId = _paymentId;
    if (token == null || token.isEmpty || paymentId == null) return;

    try {
      await _orderApiService.verifyPayment(
        sanctumToken: token,
        paymentId: paymentId,
        razorpayPaymentId: response.paymentId ?? '',
        razorpayOrderId: response.orderId ?? _gatewayOrderId ?? '',
        razorpaySignature: response.signature ?? '',
      );

      if (!mounted) return;
      context.read<CartProvider>().clear();
      Navigator.of(context).pushNamedAndRemoveUntil(
        '/order/confirm',
        (Route<dynamic> route) => route.isFirst,
      );
      if (_paymentCompleter != null && !_paymentCompleter!.isCompleted) {
        _paymentCompleter!.complete();
      }
    } on DioException catch (exception) {
      final message = _apiErrorMessage(exception.response?.data) ??
          'Payment verification failed.';
      if (_paymentCompleter != null && !_paymentCompleter!.isCompleted) {
        _paymentCompleter!.completeError(exception);
      }
      if (mounted) _showMessage(message);
    } catch (exception) {
      if (_paymentCompleter != null && !_paymentCompleter!.isCompleted) {
        _paymentCompleter!.completeError(exception);
      }
      if (mounted) {
        _showMessage('Payment verification failed.');
      }
    }
  }

  Future<void> _handlePaymentError(PaymentFailureResponse response) async {
    final token = await _authTokenStorage.readSanctumToken();
    final paymentId = _paymentId;
    if (token != null && token.isNotEmpty && paymentId != null) {
      try {
        await _orderApiService.failPayment(
          sanctumToken: token,
          paymentId: paymentId,
          reason: response.message,
        );
      } catch (_) {
        // Best-effort backend notification only.
      }
    }

    if (mounted) {
      _showMessage(response.message ?? 'Payment failed.');
    }
    if (_paymentCompleter != null && !_paymentCompleter!.isCompleted) {
      _paymentCompleter!.completeError(
        StateError(response.message ?? 'Payment failed.'),
      );
    }
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    if (mounted) {
      _showMessage('${response.walletName} selected.');
    }
  }

  int? _extractOrderId(dynamic responseData) {
    if (responseData is Map) {
      final direct = responseData['order_id'] ?? responseData['orderId'];
      if (direct is int) return direct;
      final data = responseData['data'];
      if (data is Map) {
        final nested = data['order_id'] ?? data['orderId'] ?? data['id'];
        if (nested is int) return nested;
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

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    final cartItems = summary?.items ?? const <CartSummaryItemModel>[];
    final hasOutOfStockItems =
        cartItems.any((item) => item.stock != null && item.stock! <= 0);

    return Scaffold(
      backgroundColor: AppColors.greyWhiteColor,
      appBar: AppBar(
        title: const Text('Payment'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadSummaryIfNeeded,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          children: [
            _SelectedAddressSummary(address: _address),
            const SizedBox(height: 10),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_errorMessage != null)
              _MessageCard(
                message: _errorMessage!,
                actionLabel: 'Retry',
                onAction: _loadSummaryIfNeeded,
              )
            else if (summary == null || summary.items.isEmpty)
              const _MessageCard(message: 'Your cart is empty')
            else ...[
              CartPriceDetailWidget(summary: summary.summary),
              if (hasOutOfStockItems)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: _MessageCard(message: 'Some items are out of stock'),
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
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                color: Colors.white,
                child: ElevatedButton(
                  onPressed: _isPlacingOrder || hasOutOfStockItems
                      ? null
                      : _placeOrder,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryGreenColor,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(
                    hasOutOfStockItems
                        ? 'Out of stock'
                        : (_isPlacingOrder
                            ? 'Placing order...'
                            : 'Place Order'),
                  ),
                ),
              ),
            ],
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
      padding: const EdgeInsets.all(12),
      color: Colors.white,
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
      padding: const EdgeInsets.symmetric(vertical: 8),
      color: Colors.white,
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
            title: const Text('Online Payment'),
            subtitle: const Text('Pay using card, UPI, or wallet'),
          ),
          RadioListTile<_PaymentMode>(
            value: _PaymentMode.cod,
            groupValue: value,
            onChanged: onChanged,
            title: const Text('Cash on Delivery'),
            subtitle: const Text('Pay when your order arrives'),
          ),
        ],
      ),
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
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
      color: Colors.white,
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

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:yi_app/Models/cart_summary_model.dart';
import 'package:yi_app/Providers/cart_provider.dart';

class CartPriceDetailWidget extends StatelessWidget {
  const CartPriceDetailWidget({
    super.key,
    this.summary,
    this.items = const [],
    this.showDistance = true,
  });

  final CartPriceSummaryModel? summary;
  final List<CartSummaryItemModel> items;
  final bool showDistance;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10.0),
      ),
      child: Consumer<CartProvider>(
        builder: (context, cart, child) {
          final cartSummary = summary;
          final subtotal = cartSummary?.subtotal ?? cart.subtotal;
          final total = cartSummary?.grandTotal ?? subtotal;
          final mrpTotal = cartSummary?.totalMrp ?? _totalMrp(items, subtotal);
          final productDiscount =
              cartSummary?.discount ?? _productDiscount(items);
          final savings = productDiscount > 0
              ? productDiscount
              : mrpTotal > subtotal
                  ? mrpTotal - subtotal
                  : 0.0;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Bill Details',
                style: TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 8),
              if (mrpTotal > subtotal) ...[
                _BillRow(
                  title: 'MRP',
                  value: _formatCurrency(mrpTotal),
                ),
                const SizedBox(height: 10),
              ],
              _BillRow(
                title: 'Item total',
                value: _formatCurrency(subtotal),
              ),
              const SizedBox(height: 10),
              if (savings > 0) ...[
                _BillRow(
                  title: 'Product discounts',
                  value: '-${_formatCurrency(savings)}',
                  valueColor: Colors.green,
                ),
                const SizedBox(height: 10),
              ],
              if (cartSummary != null) ...[
                _BillRow(
                  title: 'Delivery charge',
                  value: _formatDeliveryCharge(cartSummary.deliveryCharge),
                  valueColor:
                      cartSummary.deliveryCharge <= 0 ? Colors.green : null,
                  subtitle: showDistance
                      ? '(Distance: ${_formatDistance(cartSummary)})'
                      : null,
                ),
                const SizedBox(height: 10),
                _BillRow(
                  title: 'Platform fee',
                  value: _formatCurrency(cartSummary.platformFee),
                ),
                const SizedBox(height: 10),
                _BillRow(
                  title: 'Carry bag fee',
                  value: _formatCurrency(cartSummary.carryBagFee),
                ),
                if (cartSummary.lateNightCharge > 0) ...[
                  const SizedBox(height: 10),
                  _BillRow(
                    title: 'Late night charge',
                    value: _formatCurrency(cartSummary.lateNightCharge),
                  ),
                ],
              ],
              const SizedBox(height: 10),
              _BillRow(
                title: 'Grand Total',
                value: _formatCurrency(total),
                isTotal: true,
              ),
              if (savings > 0) ...[
                const SizedBox(height: 8),
                Text(
                  'You will save ${_formatCurrency(savings)} on this order',
                  style: const TextStyle(
                    color: Colors.green,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

double _totalMrp(List<CartSummaryItemModel> items, double fallbackSubtotal) {
  final total = items.fold<double>(0, (sum, item) => sum + item.totalMrp);
  return total > 0 ? total : fallbackSubtotal;
}

double _productDiscount(List<CartSummaryItemModel> items) {
  return items.fold<double>(0, (sum, item) => sum + item.discount);
}

String _formatCurrency(double amount) {
  final normalized = amount == amount.roundToDouble()
      ? amount.toStringAsFixed(0)
      : amount.toStringAsFixed(2);
  return '₹$normalized';
}

String _formatDeliveryCharge(double amount) {
  return amount <= 0 ? 'FREE' : _formatCurrency(amount);
}

String _formatDistance(CartPriceSummaryModel summary) {
  if (!summary.hasValidDistance) return 'Unavailable';
  final label = summary.distanceLabel.trim();
  if (label.isNotEmpty) return label;

  final distance = summary.distanceKm;
  if (distance <= 0) return '0 KM';
  if (distance < 1) {
    return '${(distance * 1000).round()} M';
  }

  return '${distance.toStringAsFixed(1)} KM';
}

class _BillRow extends StatelessWidget {
  const _BillRow({
    required this.title,
    required this.value,
    this.isTotal = false,
    this.valueColor,
    this.subtitle,
  });

  final String title;
  final String value;
  final bool isTotal;
  final Color? valueColor;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
      fontSize: isTotal ? 18 : 14,
    );

    final subtitleText = subtitle?.trim() ?? '';

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: subtitleText.isEmpty
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: style),
              if (subtitleText.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitleText,
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 11,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: style.copyWith(color: valueColor),
        ),
      ],
    );
  }
}

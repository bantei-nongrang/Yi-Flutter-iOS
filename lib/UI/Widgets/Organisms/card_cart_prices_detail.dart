import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:yi_app/Models/cart_summary_model.dart';
import 'package:yi_app/Providers/cart_provider.dart';

class CartPriceDetailWidget extends StatelessWidget {
  const CartPriceDetailWidget({
    super.key,
    this.summary,
    this.showDistance = true,
  });

  final CartPriceSummaryModel? summary;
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
              _BillRow(
                title: 'Item total',
                value: _formatCurrency(subtotal),
              ),
              const SizedBox(height: 10),
              if (cartSummary != null) ...[
                if (showDistance) ...[
                  _BillRow(
                    title: 'Distance',
                    value: _formatDistance(cartSummary),
                  ),
                  const SizedBox(height: 10),
                ],
                _BillRow(
                  title: 'Delivery charge',
                  value: _formatCurrency(cartSummary.deliveryCharge),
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
            ],
          );
        },
      ),
    );
  }
}

String _formatCurrency(double amount) {
  final normalized = amount == amount.roundToDouble()
      ? amount.toStringAsFixed(0)
      : amount.toStringAsFixed(2);
  return '₹$normalized';
}

String _formatDistance(CartPriceSummaryModel summary) {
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
  });

  final String title;
  final String value;
  final bool isTotal;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
      fontSize: isTotal ? 18 : 14,
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: style),
        Text(value, style: style),
      ],
    );
  }
}

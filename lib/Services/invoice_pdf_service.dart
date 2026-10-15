import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:yi_app/Models/order_detail_model.dart';

class InvoicePdfService {
  Future<Uint8List> buildInvoice(OrderDetailModel order) async {
    final document = pw.Document();
    final logoBytes =
        (await rootBundle.load('Assets/invoicelogo.png')).buffer.asUint8List();
    final logo = pw.MemoryImage(logoBytes);

    document.addPage(
      pw.MultiPage(
        pageTheme: const pw.PageTheme(
          margin: pw.EdgeInsets.all(28),
          pageFormat: PdfPageFormat.a4,
        ),
        build: (context) => [
          _header(order, logo),
          pw.SizedBox(height: 18),
          _orderSummary(order),
          pw.SizedBox(height: 14),
          _addressAndPayment(order),
          pw.SizedBox(height: 18),
          _itemsTable(order),
          pw.SizedBox(height: 18),
          _totals(order),
          pw.SizedBox(height: 24),
          pw.Divider(color: PdfColors.grey300),
          pw.SizedBox(height: 8),
          pw.Text(
            'This is a computer generated invoice for your delivered order.',
            style: const pw.TextStyle(
              fontSize: 9,
              color: PdfColors.grey600,
            ),
          ),
        ],
      ),
    );

    return document.save();
  }

  pw.Widget _header(OrderDetailModel order, pw.MemoryImage logo) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(16),
      decoration: pw.BoxDecoration(
        color: PdfColors.green50,
        borderRadius: pw.BorderRadius.circular(10),
        border: pw.Border.all(color: PdfColors.green200),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Image(
                  logo,
                  height: 68,
                  fit: pw.BoxFit.contain,
                ),
                pw.Text(
                  'Tax Invoice',
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              _smallLabel('Invoice No'),
              pw.Text(_invoiceNo(order), style: _strongText()),
              pw.SizedBox(height: 8),
              _smallLabel('Order No'),
              pw.Text(order.orderNo, style: _strongText()),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _orderSummary(OrderDetailModel order) {
    return pw.Row(
      children: [
        _summaryTile('Order Date', _emptyFallback(order.orderedAt)),
        pw.SizedBox(width: 10),
        _summaryTile('Delivered', _deliveredAt(order)),
        pw.SizedBox(width: 10),
        _summaryTile('Items', order.productCount.toString()),
      ],
    );
  }

  pw.Widget _addressAndPayment(OrderDetailModel order) {
    final address = order.address;
    final addressLines = [
      address.fullName,
      address.addressLine1,
      address.addressLine2,
      address.locality,
      address.district,
      address.pinCode,
      address.mobileNumber,
    ].where((value) => value.trim().isNotEmpty).join('\n');

    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: _boxedSection(
            title: 'Delivered to',
            child: pw.Text(
              addressLines.isEmpty ? 'Address unavailable' : addressLines,
              style: const pw.TextStyle(fontSize: 10, height: 1.35),
            ),
          ),
        ),
        pw.SizedBox(width: 12),
        pw.Expanded(
          child: _boxedSection(
            title: 'Payment',
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _detailLine('Method', _emptyFallback(order.paymentMethod)),
                pw.SizedBox(height: 6),
                _detailLine('Status', 'Paid'),
              ],
            ),
          ),
        ),
      ],
    );
  }

  pw.Widget _itemsTable(OrderDetailModel order) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.6),
      columnWidths: const {
        0: pw.FlexColumnWidth(3.4),
        1: pw.FlexColumnWidth(1),
        2: pw.FlexColumnWidth(1.4),
        3: pw.FlexColumnWidth(1.5),
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.grey100),
          children: [
            _tableHeader('Item'),
            _tableHeader('Qty'),
            _tableHeader('Rate'),
            _tableHeader('Amount'),
          ],
        ),
        ...order.products.map(
          (product) => pw.TableRow(
            children: [
              _tableCell(_productName(product)),
              _tableCell(product.quantity.toString()),
              _tableCell(_money(product.unitPrice)),
              _tableCell(_money(product.totalPrice)),
            ],
          ),
        ),
      ],
    );
  }

  pw.Widget _totals(OrderDetailModel order) {
    final summary = order.summary;
    final rows = [
      ('Sub total', summary.subtotal),
      ('Delivery charge', summary.deliveryCharge),
      ('Platform fee', summary.platformFee),
      ('Carry bag fee', summary.carryBagFee),
      ('Late night charge', summary.lateNightCharge),
    ].where((row) => _amount(row.$2) > 0).toList();

    return pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.Container(
        width: 240,
        child: pw.Column(
          children: [
            for (final row in rows) _totalLine(row.$1, _money(row.$2)),
            pw.Divider(color: PdfColors.grey400),
            _totalLine(
              'Grand total',
              _money(summary.totalAmount),
              isGrandTotal: true,
            ),
          ],
        ),
      ),
    );
  }

  pw.Widget _summaryTile(String label, String value) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.grey300),
          borderRadius: pw.BorderRadius.circular(8),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _smallLabel(label),
            pw.SizedBox(height: 4),
            pw.Text(value, style: _strongText(fontSize: 10)),
          ],
        ),
      ),
    );
  }

  pw.Widget _boxedSection({
    required String title,
    required pw.Widget child,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(title, style: _strongText()),
          pw.SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  pw.Widget _detailLine(String label, String value) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label, style: const pw.TextStyle(fontSize: 10)),
        pw.Text(value, style: _strongText(fontSize: 10)),
      ],
    );
  }

  pw.Widget _totalLine(
    String label,
    String value, {
    bool isGrandTotal = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: isGrandTotal ? 13 : 10,
              fontWeight:
                  isGrandTotal ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: isGrandTotal ? 13 : 10,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _tableHeader(String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Text(
        value,
        style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
      ),
    );
  }

  pw.Widget _tableCell(String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Text(value, style: const pw.TextStyle(fontSize: 10)),
    );
  }

  pw.Widget _smallLabel(String value) {
    return pw.Text(
      value.toUpperCase(),
      style: const pw.TextStyle(
        fontSize: 8,
        color: PdfColors.grey600,
      ),
    );
  }

  pw.TextStyle _strongText({double fontSize = 11}) {
    return pw.TextStyle(
      fontSize: fontSize,
      fontWeight: pw.FontWeight.bold,
    );
  }

  String _invoiceNo(OrderDetailModel order) {
    final sanitized = order.orderNo.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    if (sanitized.isEmpty) return 'INV-${order.orderId}';
    return 'INV-$sanitized';
  }

  String _deliveredAt(OrderDetailModel order) {
    final dates = order.products
        .map((product) => product.deliveredDate?.trim() ?? '')
        .where((value) => value.isNotEmpty)
        .toList();
    return dates.isEmpty ? 'Delivered' : dates.last;
  }

  String _productName(OrderDetailProductModel product) {
    final variant = product.fashionVariant?.label.trim().isNotEmpty == true
        ? product.fashionVariant!.label.trim()
        : product.otherVariant?.label.trim() ?? '';
    final unit = product.otherVariant == null
        ? ''
        : [
            product.otherVariant!.unitValue,
            product.otherVariant!.unit,
          ].where((value) => value.trim().isNotEmpty).join(' ');

    return [
      product.productName,
      if (variant.isNotEmpty) '($variant)',
      if (unit.isNotEmpty) unit,
    ].join(' ');
  }

  String _money(String value) {
    return 'Rs. ${_amount(value).round()}';
  }

  double _amount(String value) {
    return double.tryParse(value.replaceAll(',', '').trim()) ?? 0;
  }

  String _emptyFallback(String value) {
    final text = value.trim();
    return text.isEmpty ? '-' : text;
  }
}

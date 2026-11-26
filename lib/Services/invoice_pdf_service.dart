import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:yi_app/Models/order_detail_model.dart';

class InvoicePdfService {
  static const _green = PdfColor.fromInt(0xFF15803D);
  static const _lightGreen = PdfColor.fromInt(0xFFF0FDF4);
  static const _ink = PdfColor.fromInt(0xFF111827);
  static const _muted = PdfColor.fromInt(0xFF6B7280);
  static const _border = PdfColor.fromInt(0xFFE5E7EB);
  static const _tableFill = PdfColor.fromInt(0xFFF3F4F6);

  Future<Uint8List> buildInvoice(OrderDetailModel order) async {
    final document = pw.Document();
    final logo = await _loadLogo();
    final regularFont = pw.Font.ttf(
      await rootBundle.load('Assets/Fonts/Catamaran-Regular.ttf'),
    );
    final boldFont = pw.Font.ttf(
      await rootBundle.load('Assets/Fonts/Catamaran-Bold.ttf'),
    );
    document.addPage(pw.MultiPage(
      pageTheme: pw.PageTheme(
        margin: const pw.EdgeInsets.all(32),
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: regularFont, bold: boldFont).copyWith(
          defaultTextStyle: const pw.TextStyle(fontSize: 11, color: _ink),
        ),
      ),
      maxPages: 100,
      header: (context) => context.pageNumber == 1
          ? pw.SizedBox()
          : pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 14),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('TAX INVOICE', style: _strongText()),
                  pw.Text(_invoiceNo(order),
                      style: const pw.TextStyle(fontSize: 9, color: _muted)),
                ],
              ),
            ),
      footer: (context) => pw.Column(children: [
        pw.Divider(color: _border, thickness: 0.6),
        pw.SizedBox(height: 5),
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(
              child: pw.Text(
            'This is a computer generated invoice for your delivered order.',
            style: const pw.TextStyle(fontSize: 9, color: _muted),
          )),
          pw.SizedBox(width: 16),
          pw.Text('Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 9, color: _muted)),
        ]),
      ]),
      build: (context) => [
        _header(order, logo),
        pw.SizedBox(height: 18),
        _orderSummary(order),
        pw.SizedBox(height: 14),
        _addressAndPayment(order),
        pw.SizedBox(height: 20),
        _itemsTable(order),
        pw.SizedBox(height: 16),
        _totals(order),
      ],
    ));
    return document.save();
  }

  // Remove transparent canvas margins only in the PDF embedding. The bundled
  // PNG and every visible pixel remain unchanged, at their original resolution.
  Future<pw.ImageProvider> _loadLogo() async {
    final asset = await rootBundle.load('Assets/invoicelogo.png');
    final bytes =
        asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes);
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final frame = await codec.getNextFrame();
      final image = frame.image;
      try {
        final data =
            await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
        if (data == null) return pw.MemoryImage(bytes);
        final rgba =
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
        var left = image.width, top = image.height, right = -1, bottom = -1;
        for (var y = 0; y < image.height; y++) {
          for (var x = 0; x < image.width; x++) {
            if (rgba[(y * image.width + x) * 4 + 3] == 0) continue;
            if (x < left) left = x;
            if (x > right) right = x;
            if (y < top) top = y;
            if (y > bottom) bottom = y;
          }
        }
        if (right < left) return pw.MemoryImage(bytes);
        final width = right - left + 1, height = bottom - top + 1;
        final pixels = Uint8List(width * height * 4);
        for (var y = 0; y < height; y++) {
          final start = ((top + y) * image.width + left) * 4;
          pixels.setRange(y * width * 4, (y + 1) * width * 4, rgba, start);
        }
        return pw.RawImage(bytes: pixels, width: width, height: height);
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }

  pw.Widget _header(OrderDetailModel order, pw.ImageProvider logo) {
    return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
            pw.Image(logo,
                width: 110,
                height: 85,
                fit: pw.BoxFit.contain,
                alignment: pw.Alignment.topLeft),
            pw.SizedBox(width: 24),
            pw.Expanded(
                child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                _smallLabel('Invoice No'),
                pw.SizedBox(height: 4),
                pw.Text(_invoiceNo(order),
                    textAlign: pw.TextAlign.right, style: _strongText()),
                pw.SizedBox(height: 12),
                _smallLabel('Order No'),
                pw.SizedBox(height: 4),
                pw.Text(order.orderNo,
                    textAlign: pw.TextAlign.right, style: _strongText()),
              ],
            )),
          ]),
          pw.SizedBox(height: 14),
          pw.Text('TAX INVOICE',
              style: pw.TextStyle(
                  fontSize: 23, fontWeight: pw.FontWeight.bold, color: _ink)),
          pw.SizedBox(height: 10),
          pw.Container(height: 2, color: _green),
        ]);
  }

  pw.Widget _orderSummary(OrderDetailModel order) => pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _summaryTile('Order date', _emptyFallback(order.orderedAt)),
          pw.SizedBox(width: 10),
          _summaryTile('Delivery status',
              '${_emptyFallback(order.orderStatus)}${_deliveredAt(order).isEmpty ? '' : '\n${_deliveredAt(order)}'}'),
          pw.SizedBox(width: 10),
          _summaryTile('Total items', order.productCount.toString()),
        ],
      );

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
    return pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Expanded(
          flex: 3,
          child: _boxedSection(
              title: 'Delivered to',
              child: pw.Text(
                addressLines.isEmpty ? 'Address unavailable' : addressLines,
                style: const pw.TextStyle(fontSize: 11, lineSpacing: 3),
              ))),
      pw.SizedBox(width: 12),
      pw.Expanded(
          flex: 2,
          child: _boxedSection(
              title: 'Payment',
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  _smallLabel('Method'),
                  pw.SizedBox(height: 5),
                  pw.Text(_emptyFallback(order.paymentMethod),
                      style: _strongText()),
                  pw.SizedBox(height: 12),
                  _smallLabel('Status'),
                  pw.SizedBox(height: 5),
                  // The existing order model has no payment-status field. Do not infer
                  // payment settlement from delivery status or payment method.
                  pw.Text('Not provided',
                      style: const pw.TextStyle(fontSize: 11, color: _muted)),
                ],
              ))),
    ]);
  }

  pw.Widget _itemsTable(OrderDetailModel order) => pw.Table(
        border: const pw.TableBorder(
            horizontalInside: pw.BorderSide(color: _border, width: 0.5),
            bottom: pw.BorderSide(color: _border, width: 0.5)),
        columnWidths: const {
          0: pw.FlexColumnWidth(3.8),
          1: pw.FlexColumnWidth(0.6),
          2: pw.FlexColumnWidth(1.4),
          3: pw.FlexColumnWidth(1.5)
        },
        children: [
          pw.TableRow(
              repeat: true,
              decoration: const pw.BoxDecoration(color: _tableFill),
              children: [
                _tableCell('Item', heading: true),
                _tableCell('Qty', heading: true, numeric: true),
                _tableCell('Rate', heading: true, numeric: true),
                _tableCell('Amount', heading: true, numeric: true),
              ]),
          ...order.products.map((product) => pw.TableRow(children: [
                _tableCell(_productName(product)),
                _tableCell(product.quantity.toString(), numeric: true),
                _tableCell(_money(product.unitPrice), numeric: true),
                _tableCell(_money(product.totalPrice), numeric: true),
              ])),
        ],
      );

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
          width: 270,
          child: pw.Column(children: [
            for (final row in rows) _totalLine(row.$1, _money(row.$2)),
            pw.SizedBox(height: 8),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 12),
              decoration: pw.BoxDecoration(
                  color: _lightGreen,
                  borderRadius: pw.BorderRadius.circular(6)),
              child: _totalLine('Grand Total', _money(summary.totalAmount),
                  isGrandTotal: true),
            ),
          ]),
        ));
  }

  pw.Widget _summaryTile(String label, String value) => pw.Expanded(
          child: pw.Container(
        padding: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(
            color: _lightGreen, borderRadius: pw.BorderRadius.circular(6)),
        child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _smallLabel(label),
              pw.SizedBox(height: 6),
              pw.Text(value, style: _strongText(fontSize: 10.5)),
            ]),
      ));

  pw.Widget _boxedSection({required String title, required pw.Widget child}) =>
      pw.Container(
        padding: const pw.EdgeInsets.all(14),
        decoration: pw.BoxDecoration(
            border: pw.Border.all(color: _border, width: 0.6),
            borderRadius: pw.BorderRadius.circular(8)),
        child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(title, style: _strongText()),
              pw.SizedBox(height: 10),
              child,
            ]),
      );

  pw.Widget _totalLine(String label, String value,
          {bool isGrandTotal = false}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        child: pw.Row(children: [
          pw.Expanded(
              child: pw.Text(label,
                  style: pw.TextStyle(
                      fontSize: isGrandTotal ? 13 : 10.5,
                      color: isGrandTotal ? _green : _muted,
                      fontWeight: isGrandTotal
                          ? pw.FontWeight.bold
                          : pw.FontWeight.normal))),
          pw.SizedBox(width: 12),
          pw.Text(value,
              textAlign: pw.TextAlign.right,
              style: _strongText(fontSize: isGrandTotal ? 14 : 11)),
        ]),
      );

  pw.Widget _tableCell(String value,
          {bool heading = false, bool numeric = false}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        child: pw.Text(value,
            textAlign: numeric ? pw.TextAlign.right : pw.TextAlign.left,
            style: pw.TextStyle(
                fontSize: 10.5,
                lineSpacing: 3,
                fontWeight:
                    heading ? pw.FontWeight.bold : pw.FontWeight.normal)),
      );

  pw.Widget _smallLabel(String value) => pw.Text(value.toUpperCase(),
      style:
          const pw.TextStyle(fontSize: 8.5, color: _muted, letterSpacing: 0.6));

  pw.TextStyle _strongText({double fontSize = 11}) => pw.TextStyle(
      fontSize: fontSize, fontWeight: pw.FontWeight.bold, color: _ink);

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
    return dates.isEmpty ? '' : dates.last;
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

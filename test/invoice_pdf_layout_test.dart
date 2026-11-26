import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yi_app/Models/order_detail_model.dart';
import 'package:yi_app/Services/invoice_pdf_service.dart';

void main() {
  for (final count in [3, 80]) {
    testWidgets('Invoice renders $count items including long names',
        (tester) async {
      final order = OrderDetailModel.fromJson({
        'order_id': 42,
        'order_no': 'YI-2026-0042',
        'order_status': 'Delivered',
        'ordered_at': '16 Nov 2026, 10:30 AM',
        'payment_method': 'Cash on delivery',
        'product_count': count,
        'address': {
          'full_name': 'Sample Customer',
          'address_line_1': 'Apartment 12, Garden Residency',
          'address_line_2': 'Near Central Park, Market Road',
          'locality': 'Sample Locality',
          'district': 'Sample District',
          'pin_code': '600001',
          'mobile_number': '9000000000',
        },
        'products': List.generate(
            count,
            (i) => {
                  'product_id': i + 1,
                  'product_name': i.isEven
                      ? 'Item ${i + 1}: Organic whole grain breakfast cereal with almonds and raisins, family size'
                      : 'Item ${i + 1}: Fresh milk',
                  'quantity': 2,
                  'unit_price': '123.40',
                  'total_price': '246.80',
                  'delivered_date': '16 Nov 2026, 12:15 PM',
                }),
        'summary': {
          'subtotal': (246.80 * count).toStringAsFixed(2),
          'delivery_charge': '25',
          'platform_fee': '5',
          'carry_bag_fee': '3',
          'late_night_charge': '10',
          'total_amount': (246.80 * count + 43).toStringAsFixed(2),
        },
      });
      await tester.runAsync(() async {
        final bytes = await InvoicePdfService().buildInvoice(order);
        expect(bytes.take(4), [37, 80, 68, 70]);
        if (Platform.environment['INVOICE_PDF_QA'] == '1') {
          final file = File('tmp/pdfs/invoice-$count.pdf');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes);
        }
      });
      expect(tester.takeException(), isNull);
    });
  }
}

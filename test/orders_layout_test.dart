import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yi_app/Models/order_list_item_model.dart';
import 'package:yi_app/Screens/user_orders_screen.dart';

void main() {
  final orders = List.generate(
      8,
      (index) => OrderListItemModel(
            orderId: index + 1,
            orderNo: 'VERY-LONG-ORDER-NUMBER-0000${index + 1}',
            totalAmount: '1234.00',
            productCount: 5,
            productImages: const [],
            remainingProducts: 0,
            orderStatus: 'Delivered',
            orderDate: '2026-10-30',
            paymentMethod: 'Cash on Delivery',
          ));

  Future<void> showOrders(
      WidgetTester tester, double scale, ValueChanged<int> onOpen) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: const EdgeInsets.only(top: 24, bottom: 24),
            textScaler: TextScaler.linear(scale),
          ),
          child: child!),
      home: Scaffold(
        appBar: AppBar(title: const Text('Orders')),
        body: OrderHistoryList(orders: orders, onOpen: onOpen),
      ),
    ));
  }

  testWidgets('Four complete cards fit and additional orders scroll',
      (tester) async {
    var opened = 0;
    await showOrders(tester, 1, (id) => opened = id);
    final first = tester.getRect(find.byKey(const ValueKey('order-card-1')));
    final fourth = tester.getRect(find.byKey(const ValueKey('order-card-4')));
    expect(first.top, greaterThanOrEqualTo(80));
    expect(fourth.bottom, lessThanOrEqualTo(640 - 24 - 12));
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('View Order \u2192').first);
    expect(opened, 1);
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('order-card-8')), findsOneWidget);
  });

  testWidgets('Accessibility text grows cards without overflow',
      (tester) async {
    await showOrders(tester, 3, (_) {});
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byKey(const ValueKey('order-card-1'))).height,
        greaterThan(200));
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

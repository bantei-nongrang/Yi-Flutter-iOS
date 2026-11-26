import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yi_app/Models/cart_summary_model.dart';
import 'package:yi_app/UI/Widgets/Atoms/card_product_cart_screen.dart';

void main() {
  testWidgets('Compact cart card fits narrow screens and preserves actions',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var increments = 0, decrements = 0, removes = 0, moves = 0;
    const name = 'A long product name that needs more than two lines of text';
    final item = CartSummaryItemModel.fromJson({
      'cart_item_id': 1,
      'product_id': 1,
      'product_name': name,
      'quantity': 12,
      'unit_price': 100,
      'total_price': 1200,
    });
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Padding(
      padding: const EdgeInsets.all(18),
      child: CartProductCard(
          summaryItem: item,
          onIncrement: () => increments++,
          onDecrement: () => decrements++,
          onRemove: () => removes++,
          onMoveToWishlist: () => moves++),
    ))));
    expect(tester.takeException(), isNull);
    expect(tester.widget<Text>(find.text(name)).maxLines, 2);
    await tester.tap(find.byIcon(Icons.add));
    await tester.tap(find.byIcon(Icons.remove));
    await tester.tap(find.text('Remove'));
    await tester.tap(find.text('Move to Wishlist'));
    expect([increments, decrements, removes, moves], [1, 1, 1, 1]);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:yi_app/Providers/cart_provider.dart';
import 'package:yi_app/Screens/app_info_screen.dart';
import 'package:yi_app/UI/Widgets/Organisms/bottom_cart_container.dart';

void main() {
  for (final inset in [0.0, 24.0, 48.0]) {
    for (final nested in [false, true]) {
      testWidgets('Cart CTA consumes $inset inset once, nested=$nested',
          (tester) async {
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1;
        tester.view.padding = FakeViewPadding(bottom: inset);
        tester.view.viewPadding = FakeViewPadding(bottom: inset);
        addTearDown(tester.view.reset);
        final cart = CartProvider();
        addTearDown(cart.dispose);
        const stack = Stack(children: [BottomStickyContainer(itemCount: 1)]);
        await tester.pumpWidget(ChangeNotifierProvider.value(
          value: cart,
          child: MaterialApp(
            home: Scaffold(
              body: nested ? const SafeArea(top: false, child: stack) : stack,
            ),
          ),
        ));
        // The existing five-pixel container padding remains above the inset.
        expect(tester.getBottomRight(find.byType(TextButton)).dy,
            closeTo(800 - inset - 5, 0.01));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Final scroll content clears $inset bottom inset', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = FakeViewPadding(bottom: inset);
      tester.view.viewPadding = FakeViewPadding(bottom: inset);
      addTearDown(tester.view.reset);
      final content = List.filled(100, 'Information').join('\n');
      await tester.pumpWidget(MaterialApp(
        home: AppInfoScreen(title: 'Info', heading: 'About', content: content),
      ));
      final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
      scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
      await tester.pump();
      expect(tester.getBottomRight(find.text(content)).dy,
          lessThanOrEqualTo(800 - inset));
      expect(tester.takeException(), isNull);
    });
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:yi_app/Providers/cart_provider.dart';
import 'package:yi_app/Screens/home_screen.dart';
import 'package:yi_app/app_theme.dart';

void main() {
  testWidgets('App theme can render a basic screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.appTHeme,
        home: const Scaffold(
          body: Center(
            child: Text('Yï'),
          ),
        ),
      ),
    );

    expect(find.text('Yï'), findsOneWidget);
  });

  testWidgets('Home screen renders main content', (WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => CartProvider(),
        child: MaterialApp(
          theme: AppTheme.appTHeme,
          home: const HomeScreen(),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Yï'), findsOneWidget);
    final navigation = tester.widget<BottomNavigationBar>(
      find.byType(BottomNavigationBar),
    );
    expect(navigation.items.map((item) => item.label),
        ['Home', 'Category', 'Wishlist', 'Cart']);
  });
}

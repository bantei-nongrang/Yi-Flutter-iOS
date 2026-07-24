import 'package:flutter/material.dart';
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
            child: Text('YÏ'),
          ),
        ),
      ),
    );

    expect(find.text('YÏ'), findsOneWidget);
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

    expect(find.text('YÏ'), findsOneWidget);
    expect(find.text('Categories'), findsOneWidget);
  });
}

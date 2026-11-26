import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yi_app/Screens/Auth/login_screen.dart';
import 'package:yi_app/UI/Widgets/Organisms/login_screen_otp_sheet.dart';

void main() {
  Future<void> showWelcome(WidgetTester tester,
      {bool reduceMotion = false, double textScale = 1}) async {
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduceMotion,
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: const LoginScreen(),
    ));
    await tester.pump();
  }

  testWidgets('Logo fades without moving and respects reduced motion',
      (tester) async {
    await showWelcome(tester);
    final logo = find.byType(Image);
    final fade = find.ancestor(of: logo, matching: find.byType(FadeTransition));
    final initialRect = tester.getRect(logo);
    final heading = find.text('Welcome to Y\u00ef');
    final button = find.byType(ElevatedButton);
    final headingRect = tester.getRect(heading);
    final buttonRect = tester.getRect(button);
    await tester.pump(const Duration(seconds: 1));
    expect(
        tester.widget<FadeTransition>(fade).opacity.value, closeTo(0.6, .01));
    expect(tester.getRect(logo), initialRect);
    expect(tester.getRect(heading), headingRect);
    expect(tester.getRect(button), buttonRect);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.widget<FadeTransition>(fade).opacity.value, closeTo(1, .01));
    await showWelcome(tester, reduceMotion: true);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.widget<FadeTransition>(fade).opacity.value, 1);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('Small screen and large text fit without scrolling or overflow',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await showWelcome(tester, reduceMotion: true, textScale: 3);
    expect(find.byType(Scrollable), findsNothing);
    final logoRect = tester.getRect(find.byType(Image));
    final buttonRect = tester.getRect(find.byType(ElevatedButton));
    expect(buttonRect.bottom, lessThanOrEqualTo(480 - 32));
    await tester.drag(find.byType(LoginScreen), const Offset(0, -150));
    expect(tester.getRect(find.byType(Image)), logoRect);
    expect(tester.getRect(find.byType(ElevatedButton)), buttonRect);
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(find.byType(LoginwithMobileWidget), findsOneWidget);
  });
}

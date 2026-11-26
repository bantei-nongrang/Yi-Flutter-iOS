import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yi_app/app_theme.dart';
import 'package:yi_app/main.dart';

void main() {
  testWidgets('Successful initialization continues startup exactly once',
      (tester) async {
    final initialization = Completer<void>();
    var starts = 0;
    final startup = startApplication(
      initializeFirebase: () => initialization.future,
      startApp: () async => starts++,
    );
    await tester.pump();
    expect(starts, 0);
    expect(find.text('Retry'), findsNothing);
    initialization.complete();
    await startup;
    expect(starts, 1);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('Failure blocks startup; failed retry stays recoverable',
      (tester) async {
    var attempts = 0;
    var starts = 0;
    await startApplication(
      initializeFirebase: () async {
        attempts++;
        throw PlatformException(code: 'initialization-failed');
      },
      startApp: () async => starts++,
    );
    await tester.pumpAndSettle();
    expect(starts, 0);
    expect(attempts, 1);
    expect(find.text('Retry'), findsOneWidget);
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme, AppTheme.appTHeme);
    expect(app.initialRoute, '/');

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(starts, 0);
    expect(tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Retry waits, prevents duplicates, then opens normal startup',
      (tester) async {
    var attempts = 0;
    var starts = 0;
    final retry = Completer<void>();
    await startApplication(
      initializeFirebase: () async {
        if (++attempts == 1) throw StateError('Initialization failed');
        await retry.future;
      },
      startApp: () async {
        starts++;
        runApp(const MaterialApp(home: Scaffold(body: Text('Normal startup'))));
      },
    );
    await tester.pumpAndSettle();
    final button = find.byType(ElevatedButton);
    // Exercise the callback twice before the next frame as well as a later tap.
    final callback = tester.widget<ElevatedButton>(button).onPressed!;
    callback();
    callback();
    await tester.pump();
    expect(attempts, 2);
    expect(starts, 0);
    expect(tester.widget<ElevatedButton>(button).onPressed, isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(button);
    retry.complete();
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(starts, 1);
    expect(find.text('Normal startup'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Recovery fits a small screen with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await startApplication(
      initializeFirebase: () async => throw StateError('Initialization failed'),
      startApp: () async => fail('Startup must remain blocked'),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Retry'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Completing retry after recovery is disposed does not start app',
      (tester) async {
    var attempts = 0;
    var starts = 0;
    final retry = Completer<void>();
    await startApplication(
      initializeFirebase: () async {
        if (++attempts == 1) throw StateError('Initialization failed');
        await retry.future;
      },
      startApp: () async => starts++,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    retry.complete();
    await tester.pumpAndSettle();
    expect(starts, 0);
    expect(tester.takeException(), isNull);
  });
}

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: implementation_imports
import 'package:google_fonts/src/google_fonts_base.dart' as fonts;
import 'package:yi_app/UI/Widgets/Organisms/home_screen_app_bar.dart';
import 'package:yi_app/UI/Widgets/Organisms/home_screen_search_bar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    // Geometry tests use a local font stand-in; production keeps the original
    // Caveat styling and loading behavior. Avoid network access in widget tests.
    final fontData = await rootBundle.load('Assets/Fonts/Catamaran-SemiBold.ttf');
    final manifestData = await rootBundle.load('AssetManifest.bin');
    final logoData = await rootBundle.load('Assets/homelogo.png');
    fonts.assetManifest = _TestFontManifest();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', (message) async {
      final key = const StringCodec().decodeMessage(message);
      if (key == 'Caveat-SemiBold.ttf') return fontData;
      if (key == 'AssetManifest.bin') return manifestData;
      if (key == 'Assets/homelogo.png') return logoData;
      return null;
    });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', null);
    fonts.assetManifest = null;
  });
  for (final width in [320.0, 360.0, 412.0]) {
    testWidgets('Home header artwork fits at width $width', (tester) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const locationChannel = MethodChannel('lyokone/location');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        locationChannel,
        (call) async => 0,
      );
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(locationChannel, null));
      final boundaryKey = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        home: RepaintBoundary(
          key: boundaryKey,
          child: const Scaffold(
            body: CustomScrollView(slivers: [
              HomeScreenAppBar(),
              HomeScreenSearchBar(),
              SliverToBoxAdapter(
                child: SizedBox(
                    height: 100, child: ColoredBox(color: Colors.amber)),
              ),
            ]),
          ),
        ),
      ));
      await tester.runAsync(() async {
        await precacheImage(const AssetImage('Assets/homelogo.png'),
            tester.element(find.byType(HomeScreenAppBar)));
      });
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final image = tester.renderObject<RenderBox>(find.byType(Image));
      expect(image.size.height, closeTo(36, 0.01));
      expect(image.localToGlobal(Offset.zero).dx, closeTo(16, 0.01));
      expect(tester.widget<Image>(find.byType(Image)).fit, BoxFit.contain);
      expect(find.text('By'), findsOneWidget);
      expect(find.text('Us'), findsOneWidget);
      final locationTop =
          tester.getTopLeft(find.byIcon(Icons.location_on_outlined)).dy;
      expect(
          locationTop, greaterThan(image.localToGlobal(Offset.zero).dy + 36));

      // Optional local visual QA, without committing generated screenshots.
      if (Platform.environment['HEADER_SCREENSHOTS'] == '1') {
        final boundary = boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final screenshot = await boundary.toImage();
          final bytes =
              await screenshot.toByteData(format: ui.ImageByteFormat.png);
          final file = File('tmp/header-$width.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          screenshot.dispose();
        });
      }
    });
  }
}

class _TestFontManifest implements AssetManifest {
  @override
  List<String> listAssets() => ['Caveat-SemiBold.ttf'];

  @override
  List<AssetMetadata>? getAssetVariants(String key) => null;
}

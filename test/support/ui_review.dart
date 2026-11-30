import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const exportUiPreviews = bool.fromEnvironment('DAYFLOW_EXPORT_PREVIEWS');

class _PreviewBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get disableShadows => false;
}

void initializeUiReview() {
  if (exportUiPreviews) {
    _PreviewBinding();
  } else {
    TestWidgetsFlutterBinding.ensureInitialized();
  }
}

Future<void> loadUiReviewFonts() async {
  final font = FontLoader('PlusJakartaSans')
    ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans-Variable.ttf'));
  await font.load();
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    if (family['family'] == 'PlusJakartaSans') continue;
    final loader = FontLoader(family['family'] as String);
    for (final font in (family['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
  if (exportUiPreviews) {
    final file = File('C:/Windows/Fonts/seguiemj.ttf');
    if (await file.exists()) {
      final emoji = FontLoader('Segoe UI Emoji')
        ..addFont(file.readAsBytes().then(ByteData.sublistView));
      await emoji.load();
    }
  }
}

Future<void> exportUiReview(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String name,
) async {
  if (!exportUiPreviews) return;
  await tester.runAsync(
    () => precacheImage(
      const AssetImage('assets/images/dayflow_app_icon.png'),
      boundaryKey.currentContext!,
    ),
  );
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 300));
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final rendered = await boundary.toImage(pixelRatio: 2);
    final bytes = await rendered.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('build/ui-review');
    await directory.create(recursive: true);
    await File('${directory.path}/$name.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
    rendered.dispose();
  });
}

void configureReviewViewport(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double scale = 1,
}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 24, bottom: 20);
  tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 20);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.view.resetViewPadding);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

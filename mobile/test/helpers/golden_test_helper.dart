import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ukuran kanvas acuan resmi `DESIGN.md` (frame mobile Tunas Mekar Jaya).
const Size kDesignReferenceViewport = Size(402, 874);

bool _fontsLoaded = false;

Future<ByteData> _loadFontFile(String relativePath) async {
  final file = File(relativePath);
  if (!file.existsSync()) {
    throw StateError('Berkas font golden tidak ditemukan: ${file.path}');
  }
  final bytes = await file.readAsBytes();
  return ByteData.sublistView(bytes);
}

/// Memuat font statis asli `Inter` & `Roboto` langsung dari disk `assets/fonts/`
/// agar tangkapan layar Golden Test merender tipografi nyata tanpa deadlock FakeAsync.
Future<void> loadAppFontsForGolden() async {
  if (_fontsLoaded) {
    return;
  }

  final interLoader = FontLoader('Inter')
    ..addFont(_loadFontFile('assets/fonts/Inter-Regular.ttf'))
    ..addFont(_loadFontFile('assets/fonts/Inter-Medium.ttf'))
    ..addFont(_loadFontFile('assets/fonts/Inter-SemiBold.ttf'))
    ..addFont(_loadFontFile('assets/fonts/Inter-Bold.ttf'));

  final robotoLoader = FontLoader('Roboto')
    ..addFont(_loadFontFile('assets/fonts/Roboto-Regular.ttf'))
    ..addFont(_loadFontFile('assets/fonts/Roboto-Medium.ttf'));

  await Future.wait([
    interLoader.load(),
    robotoLoader.load(),
  ]);

  _fontsLoaded = true;
}

/// Mengunci viewport fisik pengujian ke `402 x 874 px` (`DESIGN.md`) dan memulihkannya saat teardown.
void configureGoldenViewport(
  WidgetTester tester, {
  Size size = kDesignReferenceViewport,
  double devicePixelRatio = 1.0,
}) {
  tester.view.physicalSize = size * devicePixelRatio;
  tester.view.devicePixelRatio = devicePixelRatio;

  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

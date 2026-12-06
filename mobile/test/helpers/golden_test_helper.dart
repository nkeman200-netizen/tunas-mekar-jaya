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

File? _findMaterialIconsFontFile() {
  // Platform.resolvedExecutable biasanya di `<flutter>/bin/cache/dart-sdk/bin/dart(.exe)`
  // atau `<flutter_tester>` di `<flutter>/bin/cache/artifacts/engine/...`.
  var current = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 7; i++) {
    final candidate = File(
      '${current.path}${Platform.pathSeparator}cache${Platform.pathSeparator}artifacts${Platform.pathSeparator}material_fonts${Platform.pathSeparator}materialicons-regular.otf',
    );
    if (candidate.existsSync()) {
      return candidate;
    }
    final direct = File(
      '${current.path}${Platform.pathSeparator}artifacts${Platform.pathSeparator}material_fonts${Platform.pathSeparator}materialicons-regular.otf',
    );
    if (direct.existsSync()) {
      return direct;
    }
    current = current.parent;
  }
  return null;
}

/// Memuat font statis asli `Inter`, `Roboto`, dan `MaterialIcons` langsung dari disk
/// agar tangkapan layar Golden Test merender tipografi & ikon nyata tanpa deadlock FakeAsync.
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

  final loaders = <Future<void>>[
    interLoader.load(),
    robotoLoader.load(),
  ];

  final materialFont = _findMaterialIconsFontFile();
  if (materialFont != null) {
    final bytes = await materialFont.readAsBytes();
    final iconLoader = FontLoader('MaterialIcons')
      ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
    loaders.add(iconLoader.load());
  }

  await Future.wait(loaders);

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

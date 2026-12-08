import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the app's bundled fonts before any test runs, so widget tests lay
/// text out with real glyph widths rather than the test font's squares.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await _loadFont('ChakraPetch', const [
    'assets/fonts/ChakraPetch-Regular.ttf',
    'assets/fonts/ChakraPetch-Medium.ttf',
    'assets/fonts/ChakraPetch-SemiBold.ttf',
    'assets/fonts/ChakraPetch-Bold.ttf',
  ]);
  await _loadFont('IBMPlexSans', const [
    'assets/fonts/IBMPlexSans-Variable.ttf',
  ]);
  await testMain();
}

Future<void> _loadFont(String family, List<String> assets) async {
  final loader = FontLoader(family);
  for (final asset in assets) {
    loader.addFont(rootBundle.load(asset));
  }
  await loader.load();
}

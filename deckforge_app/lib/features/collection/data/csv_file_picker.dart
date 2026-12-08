import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Asks the person to choose a CSV file and returns its text: null if they
/// cancelled, or throws [FormatException] if it isn't text.
typedef PickCsvText = Future<String?> Function();

/// The file chooser for this platform.
final csvFilePickerProvider = Provider<PickCsvText>(
  (ref) => pickCsvTextFromDevice,
);

/// Opens the platform's own file chooser for a CSV or text file.
Future<String?> pickCsvTextFromDevice() async {
  final file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: const ['csv', 'txt'],
  );
  if (file == null) return null;
  return utf8.decode(await file.readAsBytes());
}

import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Asks the person to choose a CSV file and returns its text.
abstract interface class CsvFilePicker {
  /// The chosen file's text, null if they cancelled, or throws
  /// [FormatException] if it isn't text.
  Future<String?> pickCsvText();
}

/// The file picker for this platform.
final csvFilePickerProvider = Provider<CsvFilePicker>(
  (ref) => const SystemCsvFilePicker(),
);

/// The platform's own file chooser.
class SystemCsvFilePicker implements CsvFilePicker {
  /// Creates the system picker.
  const SystemCsvFilePicker();

  @override
  Future<String?> pickCsvText() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv', 'txt'],
      withData: true,
    );
    final bytes = result?.files.single.bytes;
    if (bytes == null) return null;
    return utf8.decode(bytes);
  }
}

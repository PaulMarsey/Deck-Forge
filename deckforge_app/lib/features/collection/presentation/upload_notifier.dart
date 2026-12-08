import 'package:deckforge/core/result.dart';
import 'package:deckforge/features/collection/data/collection_repository.dart';
import 'package:deckforge/features/collection/data/csv_file_picker.dart';
import 'package:deckforge/features/collection/data/legacy_source.dart';
import 'package:deckforge/features/collection/domain/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where an import is up to.
sealed class UploadState {
  const UploadState();
}

/// Nothing imported yet this session.
final class UploadIdle extends UploadState {
  /// Creates the idle state.
  const UploadIdle();
}

/// A file is being chosen or read.
final class UploadWorking extends UploadState {
  /// Creates the working state.
  const UploadWorking();
}

/// An import finished with [cardCount] distinct cards.
@immutable
final class UploadDone extends UploadState {
  /// Creates the done state.
  const UploadDone(this.cardCount);

  /// Distinct cards imported.
  final int cardCount;

  @override
  bool operator ==(Object other) =>
      other is UploadDone && other.cardCount == cardCount;

  @override
  int get hashCode => cardCount.hashCode;
}

/// An import didn't happen, for [reason].
@immutable
final class UploadFailed extends UploadState {
  /// Creates the failed state.
  const UploadFailed(this.reason);

  /// Why it didn't happen.
  final ImportFailure reason;

  @override
  bool operator ==(Object other) =>
      other is UploadFailed && other.reason == reason;

  @override
  int get hashCode => reason.hashCode;
}

/// The upload screen's state.
final uploadProvider = NotifierProvider<UploadNotifier, UploadState>(
  UploadNotifier.new,
);

/// Runs imports and reports how they went.
class UploadNotifier extends Notifier<UploadState> {
  @override
  UploadState build() => const UploadIdle();

  /// Asks for a ManaBox CSV and imports it.
  Future<void> importManaBoxFile() async {
    state = const UploadWorking();
    final String? text;
    try {
      text = await ref.read(csvFilePickerProvider).pickCsvText();
    } on FormatException {
      state = const UploadFailed(ImportFailure.unreadable);
      return;
    }
    if (text == null) {
      state = const UploadFailed(ImportFailure.cancelled);
      return;
    }
    final result = await ref
        .read(collectionRepositoryProvider)
        .importManaBox(text);
    state = _stateFor(result);
  }

  /// Copies what the Deckforge website saved in this browser.
  Future<void> importFromWebsite() async {
    state = const UploadWorking();
    final saved = ref.read(legacySourceProvider).read();
    final result = await ref
        .read(collectionRepositoryProvider)
        .importLegacy(saved);
    state = _stateFor(result);
  }

  UploadState _stateFor(Result<Collection, ImportFailure> result) =>
      switch (result) {
        Ok(:final value) => UploadDone(value.uniqueCount),
        Err(:final failure) => UploadFailed(failure),
      };
}

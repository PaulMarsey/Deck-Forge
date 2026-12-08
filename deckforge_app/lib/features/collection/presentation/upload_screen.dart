import 'dart:async';

import 'package:deckforge/features/collection/data/legacy_source.dart';
import 'package:deckforge/features/collection/domain/collection.dart';
import 'package:deckforge/features/collection/presentation/upload_notifier.dart';
import 'package:deckforge/l10n/app_localizations.dart';
import 'package:deckforge/shared/feedback/haptics.dart';
import 'package:deckforge/shared/ui/lab_slab.dart';
import 'package:deckforge/theme/lab_colors.dart';
import 'package:deckforge/theme/lab_haptics.dart';
import 'package:deckforge/theme/lab_shapes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Where a collection comes in: a ManaBox export, or the website's data.
class UploadScreen extends ConsumerWidget {
  /// Creates the upload screen.
  const UploadScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final state = ref.watch(uploadProvider);
    final website = ref.watch(legacySourceProvider);
    final upload = ref.read(uploadProvider.notifier);
    ref.listen(uploadProvider, (_, next) => _feel(context, ref, next));
    final busy = state is UploadWorking;
    return LabPage(
      children: [
        LabSlab(
          title: l.uploadTitle,
          children: [
            Text(l.uploadBody),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.icon(
                onPressed: busy
                    ? null
                    : () => unawaited(upload.importManaBoxFile()),
                icon: const Icon(Icons.upload_file),
                label: Text(l.uploadPickCsv),
              ),
            ),
            UploadStatusLine(state: state),
          ],
        ),
        if (website.isAvailable)
          LabSlab(
            title: l.legacyTitle,
            children: [
              Text(l.legacyBody),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => unawaited(upload.importFromWebsite()),
                  child: Text(l.legacyButton),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// One haptic per import outcome, on the frame the outcome lands.
void _feel(BuildContext context, WidgetRef ref, UploadState next) {
  final haptics = LabHaptics.of(context);
  switch (next) {
    case UploadWorking():
      fireHaptic(ref, haptics.commit);
    case UploadDone():
      fireHaptic(ref, haptics.success);
    case UploadFailed(reason: ImportFailure.cancelled):
    case UploadIdle():
      break;
    case UploadFailed():
      fireHaptic(ref, haptics.reject);
  }
}

/// The line under the import button saying how the last import went.
///
/// Each outcome has its own icon and words as well as its colour.
class UploadStatusLine extends StatelessWidget {
  /// Creates the status line for [state].
  const UploadStatusLine({required this.state, super.key});

  /// The import's state.
  final UploadState state;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = LabColors.of(context);
    final line = switch (state) {
      UploadIdle() => null,
      UploadWorking() => _StatusRow(
        leading: const SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        text: l.uploadImporting,
      ),
      UploadDone(:final cardCount) => _StatusRow(
        leading: Icon(Icons.check_circle, color: colors.successOnSlab),
        text: l.uploadDone(cardCount),
      ),
      UploadFailed(:final reason) => _StatusRow(
        leading: Icon(
          reason == ImportFailure.cancelled ? Icons.info_outline : Icons.error,
          color: reason == ImportFailure.cancelled
              ? colors.onSlabMuted
              : colors.dangerOnSlab,
        ),
        text: importFailureMessage(l, reason),
      ),
    };
    return Semantics(liveRegion: true, child: line ?? const SizedBox.shrink());
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.leading, required this.text});

  final Widget leading;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: LabShapes.of(context).tightGap * 1.5,
      children: [
        leading,
        Expanded(child: Text(text)),
      ],
    );
  }
}

/// What to tell people when an import fails for [reason].
String importFailureMessage(AppLocalizations l, ImportFailure reason) =>
    switch (reason) {
      ImportFailure.noNameColumn => l.uploadFailedNoName,
      ImportFailure.empty => l.uploadFailedEmpty,
      ImportFailure.unreadable => l.uploadFailedUnreadable,
      ImportFailure.badLegacyData => l.uploadFailedLegacy,
      ImportFailure.noLegacyData => l.legacyNone,
      ImportFailure.cancelled => l.uploadCancelled,
      ImportFailure.storageFull => l.uploadFailedStorage,
    };

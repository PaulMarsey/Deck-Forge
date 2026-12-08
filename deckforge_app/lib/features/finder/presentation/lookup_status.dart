import 'dart:async';

import 'package:deckforge/features/cards/data/scryfall_client.dart';
import 'package:deckforge/features/cards/presentation/card_lookup_notifier.dart';
import 'package:deckforge/features/edhrec/data/edhrec_client.dart';
import 'package:deckforge/features/edhrec/presentation/edhrec_notifier.dart';
import 'package:deckforge/features/finder/presentation/finder_providers.dart';
import 'package:deckforge/l10n/app_localizations.dart';
import 'package:deckforge/shared/ui/lab_slab.dart';
import 'package:deckforge/theme/lab_colors.dart';
import 'package:deckforge/theme/lab_shapes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Whether there's anything about card lookups worth showing.
bool lookupNeedsShowing(LookupState state, int unlooked) =>
    state is! LookupIdle || unlooked > 0;

/// A slab saying how looking cards up on Scryfall is going: progress with
/// a Stop button, why it failed with a Try again button, or how many cards
/// are still to look up.
class LookupStatusSlab extends ConsumerWidget {
  /// Creates the slab.
  const LookupStatusSlab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final colors = LabColors.of(context);
    final state = ref.watch(cardLookupProvider);
    final unlooked = ref.watch(unlookedCardCountProvider);
    final lookup = ref.read(cardLookupProvider.notifier);
    void start() => unawaited(lookup.lookUpMissing());
    final children = switch (state) {
      LookupRunning(:final done, :final total) => <Widget>[
        Text(l.finderLookingUp(done, total)),
        LinearProgressIndicator(value: total == 0 ? null : done / total),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton(
            onPressed: lookup.stop,
            child: Text(l.finderStop),
          ),
        ),
      ],
      LookupFailed(:final reason) => <Widget>[
        _IconLine(
          icon: Icon(Icons.error, color: colors.dangerOnSlab),
          text: lookupFailureMessage(l, reason),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton(onPressed: start, child: Text(l.finderRetry)),
        ),
      ],
      LookupIdle() => <Widget>[
        _IconLine(
          icon: Icon(Icons.info_outline, color: colors.onSlabMuted),
          text: l.finderUnlooked(unlooked),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton(onPressed: start, child: Text(l.finderLookUp)),
        ),
      ],
    };
    return Semantics(liveRegion: true, child: LabSlab(children: children));
  }
}

/// What to tell people when a lookup stops for [reason].
String lookupFailureMessage(AppLocalizations l, LookupFailure reason) =>
    switch (reason) {
      LookupFailure.offline => l.finderOffline,
      LookupFailure.refused => l.finderRefused,
      LookupFailure.storageFull => l.finderStorage,
    };

/// A slab saying how checking commanders against EDHREC is going:
/// progress with a Stop button, why it failed with a Try again button, or
/// how many commanders are still to check.
class EdhrecStatusSlab extends ConsumerWidget {
  /// Creates the slab.
  const EdhrecStatusSlab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final colors = LabColors.of(context);
    final state = ref.watch(edhrecCheckProvider);
    final unchecked = ref.watch(uncheckedCommanderCountProvider);
    final check = ref.read(edhrecCheckProvider.notifier);
    void start() => unawaited(check.checkMissing());
    final children = switch (state) {
      EdhrecCheckRunning(:final done, :final total) => <Widget>[
        Text(l.finderChecking(done, total)),
        LinearProgressIndicator(value: total == 0 ? null : done / total),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton(
            onPressed: check.stop,
            child: Text(l.finderStop),
          ),
        ),
      ],
      EdhrecCheckFailed(:final reason) => <Widget>[
        _IconLine(
          icon: Icon(Icons.error, color: colors.dangerOnSlab),
          text: switch (reason) {
            EdhrecFailure.offline => l.finderEdhrecOffline,
            EdhrecFailure.refused => l.finderEdhrecRefused,
            EdhrecFailure.storageFull => l.finderStorage,
          },
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton(onPressed: start, child: Text(l.finderRetry)),
        ),
      ],
      EdhrecCheckIdle() => <Widget>[
        _IconLine(
          icon: Icon(Icons.info_outline, color: colors.onSlabMuted),
          text: l.finderUnchecked(unchecked),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton(onPressed: start, child: Text(l.finderCheck)),
        ),
      ],
    };
    return Semantics(
      liveRegion: true,
      child: LabSlab(children: children),
    );
  }
}

class _IconLine extends StatelessWidget {
  const _IconLine({required this.icon, required this.text});

  final Widget icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: LabShapes.of(context).tightGap * 1.5,
      children: [
        icon,
        Expanded(child: Text(text)),
      ],
    );
  }
}

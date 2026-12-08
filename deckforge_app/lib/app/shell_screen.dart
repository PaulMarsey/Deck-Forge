import 'dart:async';
import 'dart:math' as math;

import 'package:deckforge/app/section.dart';
import 'package:deckforge/features/cards/presentation/card_lookup_notifier.dart';
import 'package:deckforge/features/collection/domain/collection.dart';
import 'package:deckforge/features/collection/presentation/collection_notifier.dart';
import 'package:deckforge/l10n/app_localizations.dart';
import 'package:deckforge/shared/feedback/haptics.dart';
import 'package:deckforge/shared/ui/console_nav_bar.dart';
import 'package:deckforge/shared/ui/lab_header.dart';
import 'package:deckforge/theme/lab_haptics.dart';
import 'package:deckforge/theme/lab_shapes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The frame around every section: the header, and the nav bar along the
/// bottom on a phone or in the header on a wide screen.
class ShellScreen extends ConsumerWidget {
  /// Creates the frame around [shell].
  const ShellScreen({required this.shell, super.key});

  /// The router's shell, which shows the current section.
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    // A new import starts looking up its cards straight away, whichever
    // section is showing.
    ref.listen(collectionProvider, (previous, next) {
      if (previous is AsyncData<Collection> &&
          next is AsyncData<Collection> &&
          previous.value != next.value) {
        unawaited(ref.read(cardLookupProvider.notifier).lookUpMissing());
      }
    });
    final destinations = [
      for (final section in Section.values)
        ConsoleNavDestination(icon: section.icon, label: section.label(l)),
    ];
    void select(int index) {
      if (index != shell.currentIndex) {
        fireHaptic(ref, LabHaptics.of(context).select);
      }
      shell.goBranch(index, initialLocation: index == shell.currentIndex);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // Larger text needs a wider screen before the nav fits up top.
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        final wide =
            constraints.maxWidth >=
            LabShapes.of(context).wideBreakpoint * math.max(1, textScale);
        final nav = ConsoleNavBar(
          destinations: destinations,
          selectedIndex: shell.currentIndex,
          onSelected: select,
          semanticLabel: l.navLabel,
          inline: wide,
        );
        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                LabHeader(nav: wide ? nav : null),
                Expanded(child: shell),
              ],
            ),
          ),
          bottomNavigationBar: wide ? null : nav,
        );
      },
    );
  }
}

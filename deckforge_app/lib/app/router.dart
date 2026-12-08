import 'package:deckforge/app/section.dart';
import 'package:deckforge/app/shell_screen.dart';
import 'package:deckforge/features/collection/data/collection_repository.dart';
import 'package:deckforge/features/collection/presentation/collection_screen.dart';
import 'package:deckforge/features/collection/presentation/upload_screen.dart';
import 'package:deckforge/features/sections/coming_next_screen.dart';
import 'package:deckforge/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The app's one router. Each section keeps its own place when you switch
/// away and back.
final routerProvider = Provider<GoRouter>((ref) {
  final empty = ref.read(collectionRepositoryProvider).current.isEmpty;
  final router = GoRouter(
    initialLocation: empty ? Section.upload.path : Section.collection.path,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => ShellScreen(shell: shell),
        branches: [
          for (final section in Section.values)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: section.path,
                  builder: (context, state) => _screenFor(context, section),
                ),
              ],
            ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

Widget _screenFor(BuildContext context, Section section) {
  final l = AppLocalizations.of(context);
  return switch (section) {
    Section.upload => const UploadScreen(),
    Section.collection => const CollectionScreen(),
    Section.finder => ComingNextScreen(
      icon: section.icon,
      title: l.finderTitle,
      body: l.finderBody,
    ),
    Section.build => ComingNextScreen(
      icon: section.icon,
      title: l.buildTitle,
      body: l.buildBody,
    ),
    Section.upgrade => ComingNextScreen(
      icon: section.icon,
      title: l.upgradeTitle,
      body: l.upgradeBody,
    ),
    Section.life => ComingNextScreen(
      icon: section.icon,
      title: l.lifeTitle,
      body: l.lifeBody,
    ),
  };
}

import 'package:deckforge/app/launch_options.dart';
import 'package:deckforge/app/router.dart';
import 'package:deckforge/features/intro/intro_gate.dart';
import 'package:deckforge/l10n/app_localizations.dart';
import 'package:deckforge/theme/lab_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Deckforge.
class DeckforgeApp extends ConsumerWidget {
  /// Creates the app, opened with [launch].
  const DeckforgeApp({required this.launch, super.key});

  /// How the app was opened.
  final LaunchOptions launch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: LabThemes.floor,
      darkTheme: LabThemes.floor,
      themeMode: ThemeMode.dark,
      themeAnimationStyle: AnimationStyle.noAnimation,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) =>
          IntroGate(launch: launch, child: child ?? const SizedBox.shrink()),
    );
  }
}

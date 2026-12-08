import 'dart:ui' show Size;

import 'package:deckforge/app/app.dart';
import 'package:deckforge/app/launch_options.dart';
import 'package:deckforge/features/cards/data/card_data_repository.dart';
import 'package:deckforge/features/cards/data/sample_cards.dart';
import 'package:deckforge/features/collection/data/collection_repository.dart';
import 'package:deckforge/features/collection/data/sample_collection.dart';
import 'package:deckforge/features/edhrec/data/edhrec_repository.dart';
import 'package:deckforge/features/edhrec/data/sample_edhrec.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const List<(String, Size)> _screens = [
  ('phone', Size(390, 844)),
  ('desktop', Size(1280, 800)),
];

Future<void> _pumpApp(
  WidgetTester tester, {
  required Size size,
  LaunchOptions launch = const LaunchOptions(introOff: true),
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        collectionRepositoryProvider.overrideWith(
          (ref) => CollectionRepository(MemoryCollectionStore.sample()),
        ),
        cardDataRepositoryProvider.overrideWith(
          (ref) => CardDataRepository(
            MemoryCardDataStore(),
            const SampleScryfallClient(),
          ),
        ),
        edhrecRepositoryProvider.overrideWith(
          (ref) => EdhrecRepository(
            MemoryEdhrecStore(),
            const SampleEdhrecClient(),
            DateTime.now,
          ),
        ),
      ],
      child: DeckforgeApp(launch: launch),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  for (final (screen, size) in _screens) {
    testWidgets('on a $screen, opens on the collection and switches tabs', (
      tester,
    ) async {
      await _pumpApp(tester, size: size);

      expect(find.text('Arcane Signet'), findsOneWidget);

      await tester.tap(find.text('Upload'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Import ManaBox CSV'), findsOneWidget);

      await tester.tap(find.text('Finder'));
      // The finder looks its cards up as it opens, checks the commanders
      // against (sample) EDHREC decks, then ranks them.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.text('Deck finder'), findsOneWidget);
      expect(find.text('Alela, Artful Provocateur'), findsOneWidget);
      expect(find.text('Free to build around'), findsOneWidget);
      expect(find.text('9 of 12 owned · 3 to buy or proxy'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'\bRanked 1\b')), findsOneWidget);
    });
  }

  testWidgets('the opening covers the app and a tap skips it', (tester) async {
    await _pumpApp(
      tester,
      size: _screens.first.$2,
      launch: const LaunchOptions(),
    );

    expect(find.bySemanticsLabel(RegExp('Tap to skip')), findsOneWidget);

    await tester.tapAt(const Offset(20, 20));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(find.bySemanticsLabel(RegExp('Tap to skip')), findsNothing);
    expect(find.text('Arcane Signet'), findsOneWidget);
  });
}

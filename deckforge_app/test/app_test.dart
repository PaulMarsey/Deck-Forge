import 'package:deckforge/app/app.dart';
import 'package:deckforge/app/launch_options.dart';
import 'package:deckforge/features/collection/data/collection_repository.dart';
import 'package:deckforge/features/collection/data/sample_collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpApp(
  WidgetTester tester, {
  LaunchOptions launch = const LaunchOptions(introOff: true),
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        collectionRepositoryProvider.overrideWith(
          (ref) => CollectionRepository(MemoryCollectionStore.sample()),
        ),
      ],
      child: DeckforgeApp(launch: launch),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('opens on the collection and switches tabs', (tester) async {
    await _pumpApp(tester);

    expect(find.text('Arcane Signet'), findsOneWidget);

    await tester.tap(find.text('Upload'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Import ManaBox CSV'), findsOneWidget);

    await tester.tap(find.text('Finder'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Deck finder moves here next'), findsOneWidget);
  });

  testWidgets('the opening covers the app and a tap skips it', (tester) async {
    await _pumpApp(tester, launch: const LaunchOptions());

    expect(find.bySemanticsLabel(RegExp('Tap to skip')), findsOneWidget);

    await tester.tapAt(const Offset(20, 20));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(find.bySemanticsLabel(RegExp('Tap to skip')), findsNothing);
    expect(find.text('Arcane Signet'), findsOneWidget);
  });
}

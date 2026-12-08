import 'package:deckforge/app/app.dart';
import 'package:deckforge/app/launch_options.dart';
import 'package:deckforge/features/cards/data/card_data_repository.dart';
import 'package:deckforge/features/cards/data/sample_cards.dart';
import 'package:deckforge/features/collection/data/collection_repository.dart';
import 'package:deckforge/features/collection/data/sample_collection.dart';
import 'package:deckforge/features/edhrec/data/edhrec_repository.dart';
import 'package:deckforge/features/edhrec/data/sample_edhrec.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Starts Deckforge: loads saved settings before the first frame, so the
/// collection is there from the start.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(_fontLicences);
  final launch = LaunchOptions.fromUri(Uri.base);
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        if (launch.demo) ...[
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
      ],
      child: DeckforgeApp(launch: launch),
    ),
  );
}

/// The bundled fonts' licences, shown on the licences page.
Stream<LicenseEntry> _fontLicences() async* {
  const fonts = [
    ('Chakra Petch', 'assets/licenses/OFL-ChakraPetch.txt'),
    ('IBM Plex Sans', 'assets/licenses/OFL-IBMPlexSans.txt'),
  ];
  for (final (name, path) in fonts) {
    yield LicenseEntryWithLineBreaks([name], await rootBundle.loadString(path));
  }
}

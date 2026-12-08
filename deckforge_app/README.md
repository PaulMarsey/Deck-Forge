# Deckforge (Flutter)

The Flutter version of Deckforge, for Android and the web. It lives on the
`flutter` branch while it catches up with the website on `main`.

## Building

GitHub builds every push to `flutter` (see `.github/workflows/flutter.yml`):
formatting, `flutter analyze --fatal-infos`, the tests, a web build with
screenshots, and an Android APK. Download the APK from the run's
**deckforge-android** artifact and install it on your phone (allow installs
from your browser or files app when asked).

For now each build is signed with a throwaway debug key, so Android won't
install a newer build over an older one: uninstall the old one first. A
fixed signing key comes before anything is kept in the app that matters.

The job logs also carry the format fix, the resolved `pubspec.lock` and
small screenshots, base64-encoded between `@@BEGIN <name>` and `@@END`
lines.

To build locally with Flutter installed:

```sh
flutter create --platforms=android,web --project-name deckforge --org com.paulmarsey .
rm -f test/widget_test.dart
flutter pub get
flutter run
```

## Previewing on the web

- `?intro=off` skips the opening
- `?intro=0.6` holds the opening at that point on its 0–1 timeline
- `?demo=1` shows a sample collection that isn't saved, with its card
  data and made-up average decks built in, so nothing is looked up online

## Layout

- `lib/theme/` design tokens: colours (named by measured lightness), type,
  shapes, motion and haptics. The only place raw colours and durations live.
- `lib/shared/ui/` slabs, the console nav bar and the header.
- `lib/features/intro/` the opening: a pure timeline, fixed geometry, a
  seeded lightning builder and a painter that allocates nothing per frame.
- `lib/features/collection/` ManaBox import, copying from the website's
  saved data, and the collection list.
- `lib/features/cards/` card data from Scryfall: looked up 75 cards at a
  time (at most two requests a second), saved on the device, and only
  rules text and pictures for cards that can be a commander.
- `lib/features/edhrec/` EDHREC's average decks, fetched four at a time
  from the same JSON pages the website reads, kept on the device for a
  week (two days when EDHREC has none).
- `lib/features/finder/` the deck finder: every commander in the
  collection, ranked by how much of EDHREC's average deck you own free
  (fewest to buy, most owned, most popular, or by name), free commanders
  first, with the website's search (names, creature types, colour words,
  guild and shard names, EDHREC themes).

## Fonts

Chakra Petch and IBM Plex Sans, bundled under the SIL Open Font Licence
(`assets/licenses/`).

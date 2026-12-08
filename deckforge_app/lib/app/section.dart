import 'package:deckforge/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The app's six sections, in nav-bar order.
enum Section {
  /// Importing a collection.
  upload('/upload', Icons.upload_file_outlined),

  /// The cards you own.
  collection('/collection', Icons.style_outlined),

  /// Commanders you can build.
  finder('/finder', Icons.travel_explore),

  /// Building a deck.
  build('/build', Icons.handyman_outlined),

  /// Upgrading a deck.
  upgrade('/upgrade', Icons.trending_up),

  /// The life counter.
  life('/life', Icons.favorite_outline);

  const Section(this.path, this.icon);

  /// The section's address.
  final String path;

  /// The section's icon.
  final IconData icon;

  /// The section's name.
  String label(AppLocalizations l) => switch (this) {
    Section.upload => l.navUpload,
    Section.collection => l.navCollection,
    Section.finder => l.navFinder,
    Section.build => l.navBuild,
    Section.upgrade => l.navUpgrade,
    Section.life => l.navLife,
  };
}

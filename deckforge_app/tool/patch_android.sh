#!/usr/bin/env bash
# Run from deckforge_app/ after the android/ folder has been scaffolded.
#
# The scaffolded release app has no internet permission (only debug builds
# get one), and Deckforge looks cards up on Scryfall, so it's added here.
# The app's name is also given its capital letter.
set -euo pipefail

manifest=android/app/src/main/AndroidManifest.xml

if ! grep -q 'android.permission.INTERNET' "$manifest"; then
  sed -i 's#<application#<uses-permission android:name="android.permission.INTERNET"/>\n    <application#' "$manifest"
fi
sed -i 's#android:label="deckforge"#android:label="Deckforge"#' "$manifest"

grep -q 'android.permission.INTERNET' "$manifest"
echo "Patched $manifest"

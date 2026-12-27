#!/bin/sh
# Puts the site together. Fonts, sounds, icon and screenshots are the ones of the app.
set -eu
cd "$(dirname "$0")/.."
rm -rf build/site
mkdir -p build/site/assets
cp -R site/index.html site/style.css site/demo build/site/
cp App/Fonts/* App/Sounds/*.wav docs/screens/* build/site/assets/
cp App/Assets.xcassets/AppIcon.appiconset/icon.png build/site/assets/icon.png
# Every picture on the page must exist.
for file in $(grep -o 'assets/[A-Za-z0-9._-]*' site/index.html | sort -u); do test -f "build/site/$file"; done
for file in $(grep -o 'docs/screens/[a-z-]*.jpg' README.md | sort -u); do test -f "$file"; done

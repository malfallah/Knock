#!/bin/sh
# Puts the site together. Fonts, sounds, icon and screenshots are the ones of the app.
set -eu
cd "$(dirname "$0")/.."
rm -rf build/site
mkdir -p build/site/assets
cp -R site/index.html site/style.css site/demo build/site/
cp App/Fonts/* App/Sounds/*.wav docs/screens/* build/site/assets/
cp App/Assets.xcassets/AppIcon.appiconset/icon.png build/site/assets/icon.png
# The list of scenes on the front page is the one of the demo.
node site/scenes.js build/site/index.html
# Knox has to answer like in the app.
node site/check.js
node server/check.js
# Every picture on the page must exist.
for file in $(grep -o 'assets/[A-Za-z0-9._-]*' site/index.html | sort -u); do test -f "build/site/$file"; done
for file in $(grep -o 'docs/art/[a-z-]*\.[a-z]*' README.md | sort -u); do test -f "$file"; done

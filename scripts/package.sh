#!/bin/sh
set -eu

# Builds the drag-to-install disk image.
cd "$(dirname "$0")/.."
./scripts/build.sh

app="$(pwd)/.build/DerivedData/Build/Products/Release/CopyPath.app"
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")"
staging="$(pwd)/.build/dmg"
dmg="$(pwd)/.build/CopyPath-$version.dmg"

codesign --verify --deep --strict "$app"

rm -rf "$staging" "$dmg"
mkdir -p "$staging"
cp -R "$app" "$staging/CopyPath.app"
ln -s /Applications "$staging/Applications"

cat > "$staging/Read Me.txt" <<'TXT'
Copy Path
=========

1. Drag CopyPath.app onto the Applications folder.
2. Open it, then click "Open Finder Extension Settings…".
3. Turn on Copy Path under Finder extensions.

Right-click anything in Finder to copy its path.

This build is signed to run locally rather than notarised, so the first
launch needs Control-click > Open, or:

    xattr -dr com.apple.quarantine /Applications/CopyPath.app
TXT

hdiutil create \
  -volname "Copy Path" \
  -srcfolder "$staging" \
  -ov \
  -format UDZO \
  "$dmg" >/dev/null

rm -rf "$staging"
printf '%s\n' "Packaged: $dmg"

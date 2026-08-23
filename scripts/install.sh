#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
./scripts/build.sh

app_path="$(pwd)/.build/DerivedData/Build/Products/Release/CopyPath.app"
destination="/Applications/CopyPath.app"

codesign --verify --deep --strict "$app_path"

# Finder only loads extensions from a stable location, so run from /Applications.
if [ -d "$destination" ]; then
  osascript -e 'quit app "CopyPath"' 2>/dev/null || true
  rm -rf "$destination"
fi
cp -R "$app_path" "$destination"

# xcodebuild registers its own build product with Launch Services, so Finder
# would load the DerivedData copy alongside the installed one and show every
# item twice. Drop those registrations before adding the installed copy.
lsregister="/System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Versions/A/Support/lsregister"
for stale in "$(pwd)"/.build/DerivedData/Build/Products/*/CopyPath.app; do
  [ -d "$stale" ] || continue
  pluginkit -r "$stale/Contents/PlugIns/CopyPathFinderExtension.appex" 2>/dev/null || true
  "$lsregister" -u "$stale" 2>/dev/null || true
done

# Register the extension, then ask the system to turn it on. Enabling can be
# refused silently, which is what the System Settings pane below is for.
pluginkit -a "$destination/Contents/PlugIns/CopyPathFinderExtension.appex" 2>/dev/null || true
pluginkit -e use -i com.schachte.CopyPath.FinderExtension 2>/dev/null || true

# Finder caches the extensions it has loaded; relaunching picks up the new one.
killall Finder 2>/dev/null || true

printf '%s\n' "Installed: $destination"
pluginkit -m -v -p com.apple.FinderSync -i com.schachte.CopyPath.FinderExtension || true

open "$destination"

#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
xcodegen generate
xcodebuild \
  -project CopyPath.xcodeproj \
  -scheme CopyPath \
  -configuration Release \
  -derivedDataPath .build/DerivedData \
  build

printf '%s\n' "Built: $(pwd)/.build/DerivedData/Build/Products/Release/CopyPath.app"

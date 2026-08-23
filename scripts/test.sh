#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
xcodegen generate
xcodebuild \
  -project CopyPath.xcodeproj \
  -scheme CopyPath \
  -configuration Debug \
  -derivedDataPath .build/DerivedData \
  test

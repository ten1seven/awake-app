#!/bin/zsh
# Builds a Release copy of Awake.app into dist/ and zips it, signed with Apple Development, for local installs.
# Public releases go through scripts/release.sh instead.
# Usage: scripts/package.sh
set -euo pipefail
cd "${0:A:h}/.."

command -v xcodegen >/dev/null || { echo "xcodegen is required: brew install xcodegen" >&2; exit 1; }
VERSION=$(sed -n 's/^ *CFBundleShortVersionString: "\(.*\)"$/\1/p' project.yml)

echo "Generating project…"
xcodegen generate --quiet

echo "Building Release…"
xcodebuild -project Awake.xcodeproj -scheme Awake -configuration Release \
  -derivedDataPath build/DerivedData build -quiet

APP=build/DerivedData/Build/Products/Release/Awake.app
[[ -d "$APP" ]] || { echo "Build failed: $APP not found" >&2; exit 1; }

rm -rf dist && mkdir -p dist
ditto "$APP" dist/Awake.app
codesign --verify --deep --strict dist/Awake.app
ditto -c -k --keepParent dist/Awake.app "dist/Awake-$VERSION.zip"

echo "Built dist/Awake.app and dist/Awake-$VERSION.zip"
echo "Install: drag dist/Awake.app into /Applications (needed for Launch at Login), then open it."

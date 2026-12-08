#!/bin/sh
# Builds an update for an iPhone that still has the PERSONAL TEAM copy of the app, so its data can be saved with
# Settings > "Save a backup file". It uses the old team and old App Group for this build only; no project file changes.
# Installing is left to you (the command is printed at the end). Pass --unsigned to only check that it compiles.
set -eu
cd "$(dirname "$0")/.."

TEAM=CXLQP3Z58G
GROUP=group.nz.citizenship.citizenshipnz
OUT=build/personal
FLUTTER="${FLUTTER:-$(command -v flutter || echo "$HOME/Downloads/flutter/bin/flutter")}"

if [ "${1:-}" = "--unsigned" ]; then
  SIGN="CODE_SIGNING_ALLOWED=NO"
else
  SIGN="-allowProvisioningUpdates"
fi

"$FLUTTER" build ios --release --config-only --no-codesign --no-tree-shake-icons
xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath "$OUT" \
  DEVELOPMENT_TEAM="$TEAM" APP_GROUP_ID="$GROUP" $SIGN -quiet build

APP="$OUT/Build/Products/Release-iphoneos/Runner.app"
echo "Built $APP with App Group $(plutil -extract AppGroupIdentifier raw "$APP/Info.plist")"
[ "$SIGN" = "CODE_SIGNING_ALLOWED=NO" ] && exit 0
echo "To install over the existing app (do NOT delete the app first):"
echo "  xcrun devicectl device install app --device <your iPhone's identifier> $APP"

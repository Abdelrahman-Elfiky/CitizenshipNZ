#!/bin/bash
# Puts the repository's CitizenshipNZ widget into the Widget Extension folder that Xcode created on this Mac.
#
#   git fetch origin
#   git show origin/main:tools/ios/install_widget.sh | bash
#
# It replaces only CitizenshipWidget.swift, CitizenshipWidgetBundle.swift and the "kiwi" image set, after copying the
# whole folder and project.pbxproj to ~/cnz-widget-backup-<time>. It does not edit the Xcode project, Info.plist,
# entitlements or bundle identifiers, and it deletes nothing. It needs no "git pull".
#
# Optional: pass the widget folder if it cannot be found automatically:  ... | bash -s -- ios/<folder>
# CNZ_REF selects another source revision (default origin/main).
set -euo pipefail

REF="${CNZ_REF:-origin/main}"
SRC="ios/CitizenshipWidget"

die() { echo "STOPPED, nothing was changed: $1" >&2; exit 1; }

cd "$(git rev-parse --show-toplevel 2>/dev/null)" || die "run this inside the project folder."

for f in CitizenshipWidget.swift CitizenshipWidgetBundle.swift Assets.xcassets/kiwi.imageset/Contents.json Assets.xcassets/kiwi.imageset/kiwi.png; do
  git cat-file -e "$REF:$SRC/$f" 2>/dev/null || die "$REF does not contain $SRC/$f (run: git fetch origin)."
done

DIR="${1:-}"
if [ -z "$DIR" ]; then
  FOUND="$(find ios -name CitizenshipWidgetBundle.swift -not -path '*/build/*' -not -path '*/Pods/*' -not -path '*/.symlinks/*')"
  [ -n "$FOUND" ] || die "no CitizenshipWidgetBundle.swift under ios/. Pass the widget folder as an argument."
  [ "$(printf '%s\n' "$FOUND" | wc -l | tr -d ' ')" = "1" ] || die "more than one widget bundle, pass the folder used by CitizenshipWidgetExtension:
$FOUND"
  DIR="$(dirname "$FOUND")"
fi

[ -f "$DIR/CitizenshipWidgetBundle.swift" ] || die "$DIR has no CitizenshipWidgetBundle.swift."
[ -f "$DIR/CitizenshipWidget.swift" ] || die "$DIR has no CitizenshipWidget.swift, so a new file might not be part of the target. Send the list of files in that folder."
[ -d "$DIR/Assets.xcassets" ] || die "$DIR has no Assets.xcassets for the kiwi logo."

for f in "$DIR"/*.swift; do
  case "$(basename "$f")" in
    CitizenshipWidget.swift|CitizenshipWidgetBundle.swift) continue ;;
  esac
  if grep -q '^[[:space:]]*@main' "$f"; then die "$f also declares @main."; fi
  if grep -Eq '(struct|class|enum)[[:space:]]+(CitizenshipWidget|CountdownEntry|CountdownProvider|CountdownKind|SmallView|MediumView|LargeView|LogoTile|CountdownRing|Fact|StatusPill)([^A-Za-z0-9_]|$)' "$f"; then
    die "$f declares a type the CitizenshipNZ widget also declares."
  fi
done

BACKUP="$HOME/cnz-widget-backup-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP"
cp -R "$DIR" "$BACKUP/widget-folder"
if [ -f ios/Runner.xcodeproj/project.pbxproj ]; then cp ios/Runner.xcodeproj/project.pbxproj "$BACKUP/"; fi

mkdir -p "$DIR/Assets.xcassets/kiwi.imageset"
for f in CitizenshipWidget.swift CitizenshipWidgetBundle.swift Assets.xcassets/kiwi.imageset/Contents.json Assets.xcassets/kiwi.imageset/kiwi.png; do
  git show "$REF:$SRC/$f" > "$DIR/$f"
done

echo "Installed the CitizenshipNZ widget into: $DIR"
echo "Backup of the previous files:          $BACKUP"
echo
echo "Minimum iOS versions in the project (the widget's must not be higher than your iPhone's):"
grep -n "IPHONEOS_DEPLOYMENT_TARGET" ios/Runner.xcodeproj/project.pbxproj 2>/dev/null | sort -u -k2 || true

#!/bin/bash
set -euo pipefail

project_dir="$(cd "$(dirname "$0")/.." && pwd)"
cd "$project_dir"

build_root="${MACSWEEP_BUILD_ROOT:-/private/tmp/macsweep-release-build}"
app_path="$project_dir/dist/MacSweep.app"
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)"
identity="${MACSWEEP_SIGNING_IDENTITY:--}"

swift build -c release --scratch-path "$build_root"
mkdir -p "$app_path/Contents/MacOS" "$app_path/Contents/Resources"
cp "$build_root/arm64-apple-macosx/release/MacSweep" "$app_path/Contents/MacOS/MacSweep"
cp Info.plist "$app_path/Contents/Info.plist"
cp Assets/MacSweep.icns PRIVACY.md TERMS.md SECURITY.md "$app_path/Contents/Resources/"

if [[ "$identity" == "-" ]]; then
  codesign --force --sign - "$app_path"
  echo "Local build: ad hoc signed. Do not publish this binary as a normal public download."
else
  codesign --force --options runtime --timestamp --sign "$identity" "$app_path"
  echo "Developer ID signed with hardened runtime. Notarization is still required."
fi

codesign --verify --verbose=2 "$app_path"
plutil -lint "$app_path/Contents/Info.plist"
du -sh "$app_path"
echo "Built MacSweep $version at $app_path"

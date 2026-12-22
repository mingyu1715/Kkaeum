#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"
./build-helper.sh
/usr/bin/xcodebuild -project Kkaeum.xcodeproj -scheme Kkaeum -configuration Release \
    -destination 'platform=macOS,arch=arm64' -derivedDataPath "$PWD/.build/ReleaseBuild" \
    -disableAutomaticPackageResolution -skipPackageUpdates build
app="$PWD/.build/ReleaseBuild/Build/Products/Release/깨움.app"
# Xcode may attach Finder metadata to copied products after signing.
for package in "$app" "$app/Contents/PlugIns/KkaeumWidgets.appex"; do
    if /usr/bin/xattr -p com.apple.FinderInfo "$package" >/dev/null 2>&1; then
        /usr/bin/xattr -d com.apple.FinderInfo "$package"
    fi
done
/usr/bin/codesign --verify --deep --strict "$app"
"$app/Contents/MacOS/Kkaeum" --preflight

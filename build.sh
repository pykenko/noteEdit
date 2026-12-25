#!/bin/zsh
# Builds build/noteEdit.app. Pass --install to also copy it to /Applications.
set -e
cd "${0:A:h}"
if ! xcrun --find swift >/dev/null 2>&1; then
  echo "Swift not found. Install Apple's command line tools first: xcode-select --install" >&2
  exit 1
fi
swift build -c release
APP=build/noteEdit.app
rm -rf "$APP" build/AppIcon.iconset
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/AppIcon.iconset
cp "$(swift build -c release --show-bin-path)/noteEdit" "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/"
for s in 16 32 128 256 512; do
  sips -z $s $s Resources/AppIcon.png --out build/AppIcon.iconset/icon_${s}x${s}.png >/dev/null
  d=$((s*2))
  sips -z $d $d Resources/AppIcon.png --out build/AppIcon.iconset/icon_${s}x${s}@2x.png >/dev/null
done
iconutil -c icns build/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf build/AppIcon.iconset
codesign --force --sign - "$APP"
echo "Built $PWD/$APP"
if [[ "$1" == "--install" ]]; then
  rm -rf /Applications/noteEdit.app
  cp -R "$APP" /Applications/
  echo "Installed to /Applications/noteEdit.app"
fi

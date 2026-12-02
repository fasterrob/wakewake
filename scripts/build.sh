#!/bin/zsh
# Build WakeWake.app into build/.
#   ./scripts/build.sh            build only
#   ./scripts/build.sh --install  build, copy to /Applications and (re)launch
set -e
cd "$(dirname "$0")/.."

APP=build/WakeWake.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

swiftc -O Sources/WakeWake/*.swift -o "$APP/Contents/MacOS/WakeWake"

# Regenerate the icon only if it's missing (delete Resources/AppIcon.icns to re-render)
if [[ ! -f Resources/AppIcon.icns ]]; then
    TMP=$(mktemp -d)
    swift scripts/make_icon.swift "$TMP/icon.png"
    mkdir "$TMP/AppIcon.iconset"
    for s in 16 32 128 256 512; do
        sips -z $s $s "$TMP/icon.png" --out "$TMP/AppIcon.iconset/icon_${s}x${s}.png" >/dev/null
        sips -z $((s*2)) $((s*2)) "$TMP/icon.png" --out "$TMP/AppIcon.iconset/icon_${s}x${s}@2x.png" >/dev/null
    done
    iconutil -c icns "$TMP/AppIcon.iconset" -o Resources/AppIcon.icns
    rm -rf "$TMP"
fi

cp Resources/Info.plist "$APP/Contents/"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
codesign --force --sign - "$APP"
echo "Built $APP"

if [[ "$1" == "--install" ]]; then
    pkill -x WakeWake 2>/dev/null || true
    sleep 0.5
    rm -rf /Applications/WakeWake.app
    cp -R "$APP" /Applications/
    echo "Installed to /Applications/WakeWake.app"
    # Launch via Finder, not `open`: an app opened from a terminal is attributed to
    # the terminal, so the admin password dialog would say "iTerm" instead of "WakeWake".
    osascript -e 'tell application "Finder" to open POSIX file "/Applications/WakeWake.app"'
fi

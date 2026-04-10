#!/usr/bin/env bash
#
# Build Pomodoro Timer.app — a double-clickable macOS app bundle.
#
# Usage:
#   ./build-app.sh            # builds into ./build/
#   ./build-app.sh --install  # also copies the .app into ~/Applications
#
# After building, drag the .app into your Dock and launch it from there.

set -euo pipefail

APP_NAME="Pomodoro Timer"
BUNDLE_ID="com.nathanielphillips.pomodorotimer"
EXECUTABLE="PomodoroTimer"
VERSION="1.0.0"
MIN_MACOS="13.0"

REPO_ROOT="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$REPO_ROOT/build"
APP_DIR="$BUILD_DIR/$APP_NAME.app"

echo "==> Building release binary"
cd "$REPO_ROOT"
swift build -c release

echo "==> Assembling app bundle at $APP_DIR"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Resources"

cp ".build/release/$EXECUTABLE" "$APP_DIR/Contents/MacOS/$EXECUTABLE"

cat > "$APP_DIR/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>$EXECUTABLE</string>
    <key>CFBundleIdentifier</key>
    <string>$BUNDLE_ID</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundleDisplayName</key>
    <string>$APP_NAME</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleVersion</key>
    <string>$VERSION</string>
    <key>LSMinimumSystemVersion</key>
    <string>$MIN_MACOS</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticTermination</key>
    <false/>
    <key>NSSupportsSuddenTermination</key>
    <false/>
</dict>
</plist>
PLIST

# Ad-hoc sign so Gatekeeper will launch the bundle locally without a
# "cannot verify developer" prompt. (No Apple Developer ID required.)
echo "==> Ad-hoc codesigning"
codesign --force --deep --sign - "$APP_DIR"

if [[ "${1:-}" == "--install" ]]; then
    # /Applications is the system-wide folder Finder shows in its sidebar.
    # Most Macs let the owning user write to it directly; fall back to
    # ~/Applications if that ever fails.
    DEST="/Applications"
    if ! cp -R "$APP_DIR" "$DEST/" 2>/dev/null; then
        DEST="$HOME/Applications"
        mkdir -p "$DEST"
        rm -rf "$DEST/$APP_NAME.app"
        cp -R "$APP_DIR" "$DEST/"
    else
        # cp -R doesn't overwrite into an existing dir reliably; redo cleanly.
        rm -rf "$DEST/$APP_NAME.app"
        cp -R "$APP_DIR" "$DEST/"
    fi
    echo "==> Installed to $DEST/$APP_NAME.app"
fi

echo
echo "Done. App bundle: $APP_DIR"
echo "To put it in the Dock: open the folder in Finder, then drag the .app"
echo "into /Applications (or ~/Applications) and then onto your Dock."

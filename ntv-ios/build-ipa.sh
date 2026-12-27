#!/bin/bash
# Build an ad-hoc signed, TrollStore-installable IPA on macOS (Xcode command line tools required).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="nTv-iOS"
BUILD="$ROOT/build"
APP="$BUILD/Payload/$APP_NAME.app"
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"

rm -rf "$BUILD"
mkdir -p "$APP"

xcrun --sdk iphoneos clang -arch arm64 -isysroot "$SDK" \
    -miphoneos-version-min=15.0 -fobjc-arc -O2 -Wall \
    -framework UIKit -framework Foundation -framework CoreGraphics -framework AVFoundation -framework WebKit \
    -framework UniformTypeIdentifiers \
    -framework QuartzCore \
    "$ROOT/main.m" "$ROOT/AppDelegate.m" "$ROOT/M3UParser.m" \
    "$ROOT/WebViewController.m" "$ROOT/ViewController.m" \
    -o "$APP/$APP_NAME"

cp "$ROOT/Info.plist" "$APP/Info.plist"
cp "$ROOT/channels.m3u" "$APP/channels.m3u"
cp "$ROOT/ysp_channels.m3u" "$APP/ysp_channels.m3u"
cp "$ROOT"/AppIcon*.png "$APP/"

# Ad-hoc signature: TrollStore re-signs with its own trusted certificate on install.
codesign --force --sign - --entitlements "$ROOT/nTv-iOS.entitlements" \
    --generate-entitlement-der "$APP"

(cd "$BUILD" && zip -qry "$ROOT/nTv-iOS-TrollStore.ipa" Payload)
echo "OK: $ROOT/nTv-iOS-TrollStore.ipa"
ls -lh "$ROOT/nTv-iOS-TrollStore.ipa"

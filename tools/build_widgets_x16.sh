#!/bin/bash
# Builds the widget extension with Xcode 16 (iOS 18 SDK). That SDK still has the clock-hand effect, so these
# widgets move smoothly (snow, floating stickers, sweeping second hands). The app itself stays on Xcode 26.
# Usage: tools/build_widgets_x16.sh /Applications/Xcode_16.x.app BUILD_NUMBER
# Needs Plugd.xcodeproj (xcodegen generate). Writes widgets-x16/PlugdWidgets.appex and x16.log.
set -e
export DEVELOPER_DIR="$1/Contents/Developer"
xcodebuild -version | head -1
set +e
xcodebuild -project Plugd.xcodeproj -target PlugdWidgets -configuration Release -sdk iphoneos \
  SYMROOT="$PWD/x16build" OBJROOT="$PWD/x16obj" \
  IPHONEOS_DEPLOYMENT_TARGET=18.0 SWIFT_ACTIVE_COMPILATION_CONDITIONS=LIVE_CLOCK \
  CURRENT_PROJECT_VERSION="${2:-1}" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build > x16.log 2>&1
code=$?
tail -3 x16.log
if [ $code -ne 0 ] || ! grep -q "BUILD SUCCEEDED" x16.log; then
  grep -E "error:" x16.log | sed -E 's#^.*/(App|Shared|Widgets)/#\1/#' | sort -u | head -40
  exit 1
fi
rm -rf widgets-x16 && mkdir widgets-x16
cp -R x16build/Release-iphoneos/PlugdWidgets.appex widgets-x16/
ls widgets-x16/PlugdWidgets.appex

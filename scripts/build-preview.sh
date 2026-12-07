#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
upstream="$PWD/xwincode-upstream/src-tauri/preview-app"
out="$PWD/build"
app="$out/Payload/XWinCodePreview.app"
mkdir -p "$app"
sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
xcrun --sdk iphoneos swiftc -sdk "$sdk" -target arm64-apple-ios17.0 -swift-version 5 \
  -parse-as-library "$upstream"/Sources/XWinCodePreview/*.swift -o "$app/XWinCodePreview"
cp "$upstream/Info.plist" "$app/Info.plist"
plist="$app/Info.plist"
plutil -insert CFBundleExecutable -string XWinCodePreview "$plist"
plutil -insert CFBundleIdentifier -string dev.xwincode.preview "$plist"
plutil -insert CFBundleName -string XWinCodePreview "$plist"
plutil -insert CFBundlePackageType -string APPL "$plist"
plutil -insert CFBundleInfoDictionaryVersion -string 6.0 "$plist"
plutil -insert CFBundleShortVersionString -string 2.1.0 "$plist"
plutil -insert CFBundleVersion -string "${GITHUB_RUN_NUMBER:-1}" "$plist"
plutil -insert MinimumOSVersion -string 17.0 "$plist"
plutil -insert CFBundleSupportedPlatforms -json '["iPhoneOS"]' "$plist"
plutil -insert LSRequiresIPhoneOS -bool true "$plist"
plutil -insert UIDeviceFamily -json '[1]' "$plist"
plutil -insert UILaunchScreen -json '{}' "$plist"
plutil -lint "$plist"
xcrun vtool -show-build "$app/XWinCodePreview"
cd "$out"
ditto -c -k --keepParent Payload XWinCodePreview.ipa
unzip -tq XWinCodePreview.ipa

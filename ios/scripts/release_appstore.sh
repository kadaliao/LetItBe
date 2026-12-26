#!/usr/bin/env bash
set -euo pipefail

# 用法：release_appstore.sh [--no-upload]
# 签名和上传都用 App Store Connect API key，Xcode 不用登录账号：
#   APPSTORE_API_KEY_ID / APPSTORE_API_ISSUER_ID / APPSTORE_API_P8_PATH
UPLOAD=1
[[ "${1:-}" == "--no-upload" ]] && UPLOAD=0

AUTH=()
if [[ -n "${APPSTORE_API_KEY_ID:-}" && -n "${APPSTORE_API_ISSUER_ID:-}" && -n "${APPSTORE_API_P8_PATH:-}" ]]; then
  AUTH=(
    -authenticationKeyPath "$APPSTORE_API_P8_PATH"
    -authenticationKeyID "$APPSTORE_API_KEY_ID"
    -authenticationKeyIssuerID "$APPSTORE_API_ISSUER_ID"
  )
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PROJECT="$ROOT_DIR/ios/LetItBeApp/LetItBeApp.xcodeproj"
SCHEME="LetItBeApp"
BUILD_DIR="$ROOT_DIR/ios/build"
# 版本号只写在 project.yml 里，App 和小组件共用，不会再对不上
VERSION="$(sed -n 's/^ *MARKETING_VERSION: *"\(.*\)"/\1/p' "$ROOT_DIR/ios/LetItBeApp/project.yml")"
[[ -n "$VERSION" ]] || { echo "MARKETING_VERSION not found in project.yml" >&2; exit 1; }
ARCHIVE_PATH="$BUILD_DIR/LetItBeApp-$VERSION.xcarchive"
EXPORT_PATH="$BUILD_DIR/export-appstore"
EXPORT_OPTIONS="$BUILD_DIR/ExportOptions-AppStore.plist"

mkdir -p "$BUILD_DIR"

if [[ ! -f "$EXPORT_OPTIONS" ]]; then
  cat > "$EXPORT_OPTIONS" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key>
    <string>app-store-connect</string>
    <key>signingStyle</key>
    <string>automatic</string>
    <key>teamID</key>
    <string>HMDAVG9B8J</string>
    <key>stripSwiftSymbols</key>
    <true/>
    <key>uploadSymbols</key>
    <true/>
</dict>
</plist>
PLIST
fi

echo "[1/3] Archiving..."
xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE_PATH" \
  -allowProvisioningUpdates ${AUTH[@]+"${AUTH[@]}"} \
  archive

# 2.x 的正式包签名里漏了 App Group，小组件一直读不到 App 的状态。没有就别往下走。
if ! codesign -d --entitlements - "$ARCHIVE_PATH/Products/Applications/LetItBeApp.app" 2>/dev/null | grep -aq "group.com.letitbe.app"; then
  echo "Archive is missing the App Group entitlement (group.com.letitbe.app)." >&2
  exit 1
fi

echo "[2/3] Exporting ipa..."
rm -rf "$EXPORT_PATH"
xcodebuild \
  -exportArchive \
  -archivePath "$ARCHIVE_PATH" \
  -exportPath "$EXPORT_PATH" \
  -exportOptionsPlist "$EXPORT_OPTIONS" \
  -allowProvisioningUpdates ${AUTH[@]+"${AUTH[@]}"}

IPA_PATH=$(find "$EXPORT_PATH" -maxdepth 1 -name "*.ipa" | head -n 1)
if [[ -z "$IPA_PATH" ]]; then
  echo "No IPA produced. Check signing certificates/profiles." >&2
  exit 1
fi

echo "IPA ready: $IPA_PATH"

if [[ $UPLOAD == 0 ]]; then
  echo "[3/3] Skipped upload (--no-upload)."
elif [[ ${#AUTH[@]} -gt 0 ]]; then
  echo "[3/3] Uploading with App Store Connect API key..."
  xcrun altool --upload-app \
    --file "$IPA_PATH" \
    --api-key "$APPSTORE_API_KEY_ID" \
    --api-issuer "$APPSTORE_API_ISSUER_ID" \
    --p8-file-path "$APPSTORE_API_P8_PATH"
  echo "Upload complete."
else
  echo "[3/3] Skipped upload (missing API key env vars)."
  echo "Set APPSTORE_API_KEY_ID / APPSTORE_API_ISSUER_ID / APPSTORE_API_P8_PATH to enable CLI upload."
fi

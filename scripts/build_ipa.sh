#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

PROJECT="123AV.xcodeproj"
SCHEME="123AV"
BUILD_DIR="build"
APP_NAME="123AV"
BUNDLE_ID="com.skyfilm.av123"

mkdir -p "$BUILD_DIR"

if [[ -n "${TEAM_ID:-}" ]]; then
  echo "==> Signed archive build (team: $TEAM_ID)"
  ARCHIVE_PATH="$BUILD_DIR/$APP_NAME.xcarchive"
  rm -rf "$ARCHIVE_PATH" "$BUILD_DIR/signed"
  xcodebuild \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -configuration Release \
    -sdk iphoneos \
    -archivePath "$ARCHIVE_PATH" \
    DEVELOPMENT_TEAM="$TEAM_ID" \
    CODE_SIGN_STYLE=Automatic \
    archive

  EXPORT_METHOD="${EXPORT_METHOD:-development}"
  cat > "$BUILD_DIR/ExportOptions.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key>
  <string>$EXPORT_METHOD</string>
  <key>teamID</key>
  <string>$TEAM_ID</string>
  <key>signingStyle</key>
  <string>automatic</string>
  <key>stripSwiftSymbols</key>
  <true/>
  <key>compileBitcode</key>
  <false/>
  <key>destination</key>
  <string>export</string>
</dict>
</plist>
EOF

  xcodebuild \
    -exportArchive \
    -archivePath "$ARCHIVE_PATH" \
    -exportOptionsPlist "$BUILD_DIR/ExportOptions.plist" \
    -exportPath "$BUILD_DIR/signed" \
    -allowProvisioningUpdates

  IPA_PATH="$(find "$BUILD_DIR/signed" -maxdepth 1 -name '*.ipa' | head -n 1)"
  if [[ -z "$IPA_PATH" ]]; then
    echo "No IPA produced. Check signing settings and ExportOptions." >&2
    exit 1
  fi
  echo "==> Signed IPA: $ROOT_DIR/$IPA_PATH"
  exit 0
fi

echo "==> Unsigned device build (no TEAM_ID set)"
DERIVED_DATA="$BUILD_DIR/DerivedData"
rm -rf "$DERIVED_DATA" "$BUILD_DIR/Payload" "$BUILD_DIR/$APP_NAME-unsigned.ipa"

xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath "$DERIVED_DATA" \
  ARCHS=arm64 \
  ONLY_ACTIVE_ARCH=NO \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM="" \
  build | tee "$BUILD_DIR/xcodebuild.log"

APP_PATH="$DERIVED_DATA/Build/Products/Release-iphoneos/$APP_NAME.app"
if [[ ! -d "$APP_PATH" ]]; then
  echo "Build finished but $APP_PATH was not found." >&2
  exit 1
fi

mkdir -p "$BUILD_DIR/Payload"
cp -R "$APP_PATH" "$BUILD_DIR/Payload/"
(
  cd "$BUILD_DIR"
  /usr/bin/zip -qry "$APP_NAME-unsigned.ipa" Payload
)

echo "==> Unsigned IPA: $ROOT_DIR/$BUILD_DIR/$APP_NAME-unsigned.ipa"
echo "==> Bundle ID: $BUNDLE_ID"

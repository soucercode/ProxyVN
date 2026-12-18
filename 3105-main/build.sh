#!/bin/bash
# Build IPA Proxy SaRangHaeyo 3105 — chạy trên macOS có Xcode 15+.
#
#   ./build.sh                 # build bản Release, xuất IPA vào build/
#   ./build.sh --clean         # xoá build cũ rồi build lại
#   DEVICE=1 ./build.sh        # build cho iPhone thật (cần provisioning đã cấu hình)
#
# Ký & bundle id: sửa trong Xcode (Signing & Capabilities) trước khi chạy.
# Bắt buộc giữ: com.apple.mobile.MobileHouseArrest + entitlements container,
# không có quyền đó thì app không mở được container game để patch.

set -euo pipefail
cd "$(dirname "$0")"

SCHEME="ThreeOneOSFive"
PROJECT="ThreeOneOSFive.xcodeproj"
OUT="build"

if [ "${1:-}" = "--clean" ]; then
  rm -rf "$OUT" "$PROJECT"/*.xcworkspace 2>/dev/null || true
  xcodebuild -project "$PROJECT" -scheme "$SCHEME" clean >/dev/null
  echo "[1/3] Đã xoá build cũ"
fi

mkdir -p "$OUT"

echo "[1/3] Build archive (Release)…"
xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -archivePath "$OUT/ProxySaRangHaeyo.xcarchive" \
  -allowProvisioningUpdates \
  archive

echo "[2/3] Export IPA…"
# Nếu đã có ExportOptions.plist thì dùng, không thì export development tự động.
if [ -f ExportOptions.plist ]; then
  xcodebuild -exportArchive \
    -archivePath "$OUT/ProxySaRangHaeyo.xcarchive" \
    -exportPath "$OUT/ipa" \
    -exportOptionsPlist ExportOptions.plist \
    -allowProvisioningUpdates
else
  xcodebuild -exportArchive \
    -archivePath "$OUT/ProxySaRangHaeyo.xcarchive" \
    -exportPath "$OUT/ipa" \
    -exportOptionsPlist <(cat <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>development</string>
  <key>signingStyle</key><string>automatic</string>
  <key>stripSwiftSymbols</key><true/>
  <key>compileBitcode</key><false/>
</dict>
</plist>
PLIST
) \
    -allowProvisioningUpdates
fi

echo "[3/3] Xong:"
ls -lh "$OUT/ipa"/*.ipa
echo
echo "Kiểm tra nhanh bản build:"
/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$OUT/ProxySaRangHaeyo.xcarchive/Products/Applications/ThreeOneOSFive.app/Info.plist" | sed 's/^/  version: /'
/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$OUT/ProxySaRangHaeyo.xcarchive/Products/Applications/ThreeOneOSFive.app/Info.plist" | sed 's/^/  build:   /'
/usr/libexec/PlistBuddy -c 'Print :MinimumOSVersion' "$OUT/ProxySaRangHaeyo.xcarchive/Products/Applications/ThreeOneOSFive.app/Info.plist" | sed 's/^/  iOS min: /'

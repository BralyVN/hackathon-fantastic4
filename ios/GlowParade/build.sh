#!/bin/bash
# Build và cài app iOS Glow Parade (bản Swift) lên iPhone thật đang cắm, hoặc lên Simulator.
#   ./build.sh                 → iPhone thật đầu tiên đang cắm (gỡ bản cũ, cài mới, mở app)
#   ./build.sh <UDID>          → iPhone có UDID này
#   ./build.sh sim [tên máy]   → Simulator (mặc định "iPhone 17")
# Gỡ bản cũ trước khi cài: dữ liệu chơi trên máy bị xoá, máy nào cũng bắt đầu từ Màn 1.
set -euo pipefail
cd "$(dirname "$0")"
BUNDLE=com.braly.hackathon.fireflymaze
DD="${DERIVED_DATA:-/tmp/glowparade-build}"

if [[ "${1:-}" == "sim" ]]; then
  NAME="${2:-iPhone 17}"
  xcodebuild -project GlowParade.xcodeproj -scheme GlowParade -configuration Debug \
    -destination "platform=iOS Simulator,name=$NAME" -derivedDataPath "$DD" build -quiet
  APP="$DD/Build/Products/Debug-iphonesimulator/GlowParade.app"
  xcrun simctl boot "$NAME" 2>/dev/null || true
  xcrun simctl uninstall "$NAME" "$BUNDLE" 2>/dev/null || true
  xcrun simctl install "$NAME" "$APP"
  xcrun simctl launch "$NAME" "$BUNDLE"
  exit 0
fi

UDID="${1:-}"
if [[ -z "$UDID" ]]; then
  UDID=$(xcrun devicectl list devices 2>/dev/null | awk '/available \(paired\)|connected/ {for(i=1;i<=NF;i++) if ($i ~ /^[0-9A-F]{8}-[0-9A-F]{16}$/ || $i ~ /^[0-9A-F-]{36}$/) {print $i; exit}}')
fi
[[ -n "$UDID" ]] || { echo "Không thấy iPhone nào đang cắm (xcrun devicectl list devices)."; exit 1; }
echo "Máy: $UDID"

xcodebuild -project GlowParade.xcodeproj -scheme GlowParade -configuration Debug \
  -destination "id=$UDID" -derivedDataPath "$DD" -allowProvisioningUpdates build -quiet
APP="$DD/Build/Products/Debug-iphoneos/GlowParade.app"

xcrun devicectl device uninstall app --device "$UDID" "$BUNDLE" 2>/dev/null || true
xcrun devicectl device install app --device "$UDID" "$APP"
xcrun devicectl device process launch --device "$UDID" --terminate-existing "$BUNDLE" || \
  echo "Đã cài. Nếu app không tự mở: trên iPhone vào Cài đặt > Cài đặt chung > VPN & Quản lý thiết bị, bấm Tin cậy rồi mở app."

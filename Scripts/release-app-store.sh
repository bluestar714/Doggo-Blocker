#!/bin/bash
# Mac App Store 用にアーカイブし、署名済みの pkg を書き出す。
#   Scripts/release-app-store.sh            build/app-store/ に pkg を作る
#   Scripts/release-app-store.sh --upload   App Store Connect にアップロードする
# 事前に AppStore/Local.xcconfig へ DEVELOPMENT_TEAM を設定し、Xcode にログインしておく。
set -euo pipefail
cd "$(dirname "$0")/.."

case "${1:-}" in
    "") destination=export ;;
    --upload) destination=upload ;;
    *) echo "使い方: $0 [--upload]" >&2; exit 2 ;;
esac

if ! grep -Eq '^DEVELOPMENT_TEAM *= *[A-Z0-9]{10}' AppStore/Local.xcconfig 2>/dev/null; then
    echo "AppStore/Local.xcconfig に DEVELOPMENT_TEAM = <チームID> を設定してください" >&2
    exit 1
fi

out=build/app-store
mkdir -p "$out"
cp AppStore/ExportOptions.plist "$out/ExportOptions.plist"
plutil -replace destination -string "$destination" "$out/ExportOptions.plist"

xcodebuild -project DoggoBlocker.xcodeproj -scheme DoggoBlocker \
    -destination 'generic/platform=macOS' -archivePath "$out/DoggoBlocker.xcarchive" \
    -allowProvisioningUpdates -quiet archive
xcodebuild -exportArchive -archivePath "$out/DoggoBlocker.xcarchive" -exportPath "$out" \
    -exportOptionsPlist "$out/ExportOptions.plist" -allowProvisioningUpdates

echo "完了: $destination ($out)"

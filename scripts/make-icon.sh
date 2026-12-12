#!/bin/bash
# 从同一个 Icon Composer 工程生成双外观资源、兼容图标和系统渲染预览。
# 本地改图后运行，CI 只消费成品。
set -euo pipefail
cd "$(dirname "$0")/.."

ICTOOL="/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool"
OUT="brand/composer"
SRC="$OUT/AppIcon.icon"
mkdir -p .build
WORK="$(mktemp -d .build/app-icon.XXXXXX)"
trap 'rm -rf "$WORK"' EXIT

# 名称和最低系统与 build-app.sh 的 Info.plist 对齐。
xcrun actool "$SRC" --compile "$WORK" --app-icon AppIcon \
    --platform macosx --target-device mac --minimum-deployment-target 14.0 \
    --output-partial-info-plist "$WORK/icon.plist" --warnings --errors --output-format human-readable-text
for key in CFBundleIconFile CFBundleIconName; do
    [[ "$(plutil -extract "$key" raw "$WORK/icon.plist")" == AppIcon ]]
done
for rendition in Default Dark; do
    "$ICTOOL" "$SRC" --export-image \
        --output-file "$WORK/$rendition.png" \
        --platform macOS --rendition "$rendition" \
        --width 256 --height 256 --scale 1 >/dev/null
done

test -s "$WORK/Assets.car"
test -s "$WORK/AppIcon.icns"
mv "$WORK"/{Assets.car,AppIcon.icns,Default.png,Dark.png} "$OUT/"

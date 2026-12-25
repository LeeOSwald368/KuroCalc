#!/bin/bash
# 构建 KuroCalc.app（Universal：arm64 + x86_64），并打包成 DMG 用于 Release 附件。
# 用法：./build.sh
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release --arch arm64 --arch x86_64
BIN=".build/release/KuroCalc"

APP="dist/KuroCalc.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/KuroCalc"
cp Info.plist "$APP/Contents/Info.plist"
if [ -f AppIcon.icns ]; then
  cp AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi

# ad-hoc 签名（没有 Developer ID 证书时的做法）
codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || true

# DMG 磁盘映像：双击挂载后直接双击 app 运行，无需安装
DMG="dist/KuroCalc.dmg"
rm -f "$DMG"
STAGE="$(mktemp -d)"
cp -R "$APP" "$STAGE/KuroCalc.app"
ln -s /Applications "$STAGE/Applications"
hdiutil create -quiet -volname "KuroCalc" -srcfolder "$STAGE" -ov -format UDZO "$DMG"
rm -rf "$STAGE"

echo "built: $APP"
echo "dmg:   $DMG"
echo "run:   open \"$APP\""

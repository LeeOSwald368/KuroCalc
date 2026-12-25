#!/bin/bash
# 构建 KuroCalc.app（Universal：arm64 + x86_64），并打包成 zip 用于 Release 附件。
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

# 发布用压缩包（保留 .app 包结构，解压后双击即可运行，无需安装）
ZIP="dist/KuroCalc-macOS.zip"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"

echo "built: $APP"
echo "zip:   $ZIP"
echo "run:   open \"$APP\""

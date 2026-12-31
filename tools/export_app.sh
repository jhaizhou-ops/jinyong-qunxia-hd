#!/usr/bin/env bash
# 导出 App 本体。用法：tools/export_app.sh macos|windows|linux|android|ios
# 先把两个「源码用」的资源包解压到仓库根目录，见 README。
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:-}" in
  macos)   preset=App-macOS;   out=build/金庸群侠小传.app ;;
  windows) preset=App-Windows; out=build/windows/金庸群侠小传.exe ;;
  linux)   preset=App-Linux;   out=build/linux/金庸群侠小传.x86_64 ;;
  android) preset=App-Android; out=build/kyshd.apk ;;
  ios)     preset=App-iOS;     out=build/ios/kyshd.ipa ;;
  *) echo "用法：$0 macos|windows|linux|android|ios"; exit 2 ;;
esac
if [ -z "${GODOT:-}" ]; then
  for g in godot /Applications/Godot.app/Contents/MacOS/Godot /Applications/Godot_mono.app/Contents/MacOS/Godot; do
    if command -v "$g" >/dev/null 2>&1; then GODOT=$g; break; fi
  done
fi
[ -n "${GODOT:-}" ] || { echo "找不到 Godot 4.7.2，请用 GODOT=<路径> 指定"; exit 1; }
[ -f game/fonts/wenkai.ttf ] || { echo "缺「美术资源包-源码用.zip」：解压到仓库根目录"; exit 1; }
[ -f game/core/event/scripts/index.json ] || { echo "缺「游戏资源包-源码用.zip」：解压到仓库根目录"; exit 1; }
mkdir -p "$(dirname "$out")"
"$GODOT" --headless --path game --import
"$GODOT" --headless --path game --export-release "$preset" "../$out"
[ -e "$out" ] && echo "导出完成：$out"

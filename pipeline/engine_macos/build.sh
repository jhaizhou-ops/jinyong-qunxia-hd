#!/bin/bash
# 自编 macOS 导出模板（2026-12-20，修 M1/M2 Mac 卡死）：Godot 4.7.2（提交 ed1daf0）+ metal-fence-125941.patch
#   补丁 = godotengine/godot#125941「Metal: signal frame fences from a completed handler」（修 #119436，已进 master/4.9，未回移 4.7）
#   手工移植到 4.7.2（4.7.2 的 fence 分 FenceEvent / FenceSemaphore 两种，原补丁套不上；改法与原补丁逐行对应）
# 产物：work/engine-macos/macos-kys.zip（官方 4.7.2 mono 版 macos.zip 里只换 release 通用二进制，debug 原样）
# 配置照官方模板：production=yes、module_mono_enabled=yes、arm64 与 x86_64 各编一份再 lipo；带 ANGLE、AccessKit、MoltenVK（静态）
# 用法：在项目根目录运行  bash pipeline/engine_macos/build.sh   （首次要下源码和依赖；M5 Max 上两架构合计约 7 分钟；不要和导出同时跑）
set -eu
cd "$(dirname "$0")/../.."
ROOT=$PWD
W=$ROOT/work/engine-macos
SRC=$W/src
OFFICIAL="$HOME/Library/Application Support/Godot/export_templates/4.7.2.stable.mono/macos.zip"
MVK_VER=v1.4.2
mkdir -p "$W"
if ! test -e "$SRC/SConstruct"; then
  mkdir -p "$SRC"
  curl -fLsS --retry 2 https://codeload.github.com/godotengine/godot/tar.gz/ed1daf0bf001b61586d9930840f2f1394092c079 -o "$W/source.tgz"
  tar -xzf "$W/source.tgz" -C "$SRC" --strip-components 1
  (cd "$SRC" && patch -p1 < "$ROOT/pipeline/engine_macos/metal-fence-125941.patch")
fi
grep -q "Ported from godotengine/godot#125941" "$SRC/drivers/metal/rendering_device_driver_metal3.cpp"
# 提交号：源码包没有 .git，Godot 会把 GODOT_VERSION_HASH 编成空串；内置与材质着色器的缓存键含它（servers/rendering/renderer_rd/shader_rd.cpp），
# 空串时编辑器（官方版，带 ed1daf0）预烘焙进包的着色器全部对不上、运行时现编。写一个只有 HEAD 的 .git 让 SCons 读到官方提交号
mkdir -p "$SRC/.git" && echo ed1daf0bf001b61586d9930840f2f1394092c079 > "$SRC/.git/HEAD"
# 依赖：ANGLE、AccessKit 用 Godot 自带脚本装进 src/bin/build_deps；MoltenVK 用 Khronos 发布的静态通用库（Homebrew 的只有 arm64）
(cd "$SRC" && { test -d bin/build_deps/angle || python3 misc/scripts/install_angle.py; } && { test -d bin/build_deps/accesskit || python3 misc/scripts/install_accesskit.py; })
MVK="$W/deps/MoltenVK/MoltenVK/static/MoltenVK.xcframework"
if ! test -f "$MVK/macos-arm64_x86_64/libMoltenVK.a"; then
  mkdir -p "$W/deps" && (cd "$W/deps" && curl -fLsS --retry 2 "https://github.com/KhronosGroup/MoltenVK/releases/download/$MVK_VER/MoltenVK-macos.tar" -o MoltenVK-macos.tar && tar -xf MoltenVK-macos.tar)
fi
cd "$SRC"
for a in arm64 x86_64; do
  scons platform=macos target=template_release arch=$a production=yes module_mono_enabled=yes vulkan_sdk_path="$MVK" -j"$(sysctl -n hw.ncpu)" > "$W/build-release-$a.log" 2>&1
  grep -q "MoltenVK found at: $MVK" "$W/build-release-$a.log"
done
grep -q ed1daf0bf001b61586d9930840f2f1394092c079 "$SRC/core/version_hash.gen.cpp"
# Intel 切片依赖修正（12-21，Intel Mac 玩家报 1.1.2 启动即闪退「Library not loaded: @rpath/libswiftCoreMedia.dylib」）：
# 本机 SDK 下 x86_64 链接把 CMSampleBufferGetImageBuffer 绑到了 libswiftCoreMedia（arm64 与官方模板都绑系统 CoreMedia.framework），
# Intel Mac 上找不到它。把这条装载名改回系统 CoreMedia（该符号就由 CoreMedia 导出），再核对两个切片都不剩 @rpath 依赖
install_name_tool -change @rpath/libswiftCoreMedia.dylib /System/Library/Frameworks/CoreMedia.framework/Versions/A/CoreMedia bin/godot.macos.template_release.x86_64.mono
for a in arm64 x86_64; do
  ! otool -L bin/godot.macos.template_release.$a.mono | grep -q "@rpath/"
done
lipo -create bin/godot.macos.template_release.arm64.mono bin/godot.macos.template_release.x86_64.mono -output "$W/godot_macos_release.universal"
# 拼模板：官方 macos.zip 解开，只换 release 通用二进制，再打包
rm -rf "$W/tpl" && mkdir -p "$W/tpl" && cd "$W/tpl"
unzip -q "$OFFICIAL"
cp "$W/godot_macos_release.universal" macos_template.app/Contents/MacOS/godot_macos_release.universal
candidate="$W/macos-kys.$$.zip"
zip -qry "$candidate" .
unzip -tq "$candidate"
mv -f "$candidate" "$W/macos-kys.zip"
shasum -a 256 "$W/macos-kys.zip" "$W/godot_macos_release.universal"
echo "OK $W/macos-kys.zip"

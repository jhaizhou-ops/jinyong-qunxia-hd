#!/bin/bash
# 自编 iOS 导出模板：Godot 4.7.2（提交 ed1daf0）+ keyboard-zh.patch（放行第三方键盘；起名等输入默认中文键盘，保留地球键）+ ios-single-audio-owner.patch + Metal fence 修复（engine_macos/metal-fence-125941.patch）+ GPU 挂起诊断（metal-hang-diagnosis.patch）+ A13 采样器槽位修复（metal-sampler-slots.patch）
# 产物：work/engine-ios/ios-kys.zip（官方 ios.zip 里的真机 release / debug 库换成本补丁版）
# 用法：在项目根目录运行  bash pipeline/engine_ios/build.sh   （下载源码后约 6–10 分钟；不要和导出同时跑）
set -eu
cd "$(dirname "$0")/../.."
ROOT=$PWD
W=$ROOT/work/engine-ios
SRC=$W/src
OFFICIAL="$HOME/Library/Application Support/Godot/export_templates/4.7.2.stable.mono/ios.zip"
mkdir -p "$W"
if ! test -e "$SRC/SConstruct"; then
  mkdir -p "$SRC"
  curl -fLsS --retry 2 https://codeload.github.com/godotengine/godot/tar.gz/ed1daf0bf001b61586d9930840f2f1394092c079 -o "$W/source.tgz"
  tar -xzf "$W/source.tgz" -C "$SRC" --strip-components 1
  (cd "$SRC" && patch -p1 < "$ROOT/pipeline/engine_ios/keyboard-zh.patch")
fi
grep -q "textInputMode" "$SRC/drivers/apple_embedded/godot_keyboard_input_view.mm"
# 提交号（12-20 性能线）：源码包没有 .git，GODOT_VERSION_HASH 会编成空串；着色器缓存键含它（servers/rendering/renderer_rd/shader_rd.cpp），
# 空串时资源包里官方编辑器（ed1daf0）预烘焙的着色器全部对不上、真机运行时现编。写一个只有 HEAD 的 .git 让 SCons 读到官方提交号
mkdir -p "$SRC/.git" && echo ed1daf0bf001b61586d9930840f2f1394092c079 > "$SRC/.git/HEAD"
# Keep Dummy and CoreAudio mutually exclusive across focus changes.
cd "$SRC"
if ! grep -q 'AudioDriver::get_singleton() == &audio_driver' drivers/apple_embedded/os_apple_embedded.mm; then
  patch -p1 < "$ROOT/pipeline/engine_ios/ios-single-audio-owner.patch"
fi
grep -q 'AudioDriver::get_singleton() == &audio_driver' drivers/apple_embedded/os_apple_embedded.mm
grep -q 'AudioDriver::get_singleton() != ad ||' drivers/coreaudio/audio_driver_coreaudio.mm
# Metal 帧 fence 修复（12-21，iPad mini 7 玩家报不定时卡死，与 M1 Mac 同一引擎 bug godot#119436）：与 Mac 模板同一补丁，drivers/metal 两平台共用
if ! grep -q "Ported from godotengine/godot#125941" drivers/metal/rendering_device_driver_metal3.cpp; then
  patch -p1 < "$ROOT/pipeline/engine_macos/metal-fence-125941.patch"
fi
grep -q "Ported from godotengine/godot#125941" drivers/metal/rendering_device_driver_metal3.cpp
# GPU 挂起诊断（12-20，iPad mini 7 仍报 kIOGPUCommandBufferCallbackErrorHang，M5 复现不了）：命令缓冲开逐编码器错误状态；
# 每个视口的命令包一层「VP <编号> 宽x高」调试组（发行版也保留标签）；失败时日志打出未完成编码器的标签与调试组。编号对应游戏日志里的 VPMAP 行
if ! grep -q "KYS GPU hang diagnosis" drivers/metal/rendering_device_driver_metal3.cpp; then
  patch -p1 < "$ROOT/pipeline/engine_ios/metal-hang-diagnosis.patch"
fi
grep -q "KYS GPU hang diagnosis" drivers/metal/rendering_device_driver_metal3.cpp
grep -q "KYS GPU hang diagnosis" servers/rendering/renderer_viewport.cpp
# A13 及更老的 iPhone／iPad 人物不显示（12-23，iPad 9 玩家报）：这些显卡不在 Metal3 家族，引擎按槽位绑定，每个着色器只有 16 个采样器槽，
# 而场景着色器固定声明 18 个，用到最后两个（各向异性＋重复，人物贴图正是）就编译失败。改成只给真正用到的采样器分槽；旧的坏缓存自动重建。
# 本机复现：给 Mac 引擎套 pipeline/engine_macos/fake-a13-test.patch，运行时设 KYS_FAKE_A13=1（只供测试，不进发布模板）
if ! grep -q "KYS sampler slots" drivers/metal/rendering_shader_container_metal.cpp; then
  patch -p1 < "$ROOT/pipeline/engine_ios/metal-sampler-slots.patch"
fi
for f in metal3_objects.cpp rendering_device_driver_metal.cpp rendering_shader_container_metal.cpp rendering_shader_container_metal.h; do
  grep -q "KYS sampler slots" "drivers/metal/$f"
done
for t in template_release template_debug; do
  scons platform=ios target=$t arch=arm64 production=yes -j"$(sysctl -n hw.ncpu)" > "$W/build-$t.log" 2>&1
done
grep -q ed1daf0bf001b61586d9930840f2f1394092c079 "$SRC/core/version_hash.gen.cpp"
for t in template_release template_debug; do
  test "$(strings "$SRC/bin/libgodot.ios.$t.arm64.a" | grep -c ed1daf0bf001b61586d9930840f2f1394092c079)" -gt 0
done
# 拼模板：官方 ios.zip 解开，换真机库，再打包
rm -rf "$W/tpl" && mkdir -p "$W/tpl" && cd "$W/tpl"
unzip -q "$OFFICIAL"
cp "$SRC/bin/libgodot.ios.template_release.arm64.a" libgodot.ios.release.xcframework/ios-arm64/libgodot.a
cp "$SRC/bin/libgodot.ios.template_debug.arm64.a" libgodot.ios.debug.xcframework/ios-arm64/libgodot.a
mkdir -p "$W/lib"
for t in template_release template_debug; do
  cp "$SRC/bin/libgodot.ios.$t.arm64.a" "$W/lib/"
done
candidate="$W/ios-kys.$$.zip"
zip -qry "$candidate" .
unzip -tq "$candidate"
mv -f "$candidate" "$W/ios-kys.zip"
shasum -a 256 "$W/ios-kys.zip"
echo "OK $W/ios-kys.zip"

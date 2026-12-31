#!/bin/bash
# 自编安卓导出模板（2026-12-23）：Godot 4.7.2（提交 ed1daf0）+ powervr-shader-lock-123614.patch
#   补丁 = godotengine/godot#123614（10-06 进 4.8，未回移 4.7）：PowerVR 显卡的着色器编译器不能多线程同时用，会闪退；给它加一把锁，别的显卡不走这段
#   手工移植：4.7 的 memdelete 不收空指针，释放处要自己判空
# 产物：work/engine-android/android-kys.apk（官方 mono 版 android_release.apk 里只换 arm64 的 libgodot_android.so，其余原样）
# 配置照官方模板：production=yes、module_mono_enabled=yes、带 Swappy
# 用法：在项目根目录运行  bash pipeline/engine_android/build.sh   （不要和导出同时跑）
set -eu
cd "$(dirname "$0")/../.."
ROOT=$PWD
W=$ROOT/work/engine-android
SRC=$W/src
HASH=ed1daf0bf001b61586d9930840f2f1394092c079
OFFICIAL="$HOME/Library/Application Support/Godot/export_templates/4.7.2.stable.mono/android_release.apk"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
mkdir -p "$W"
if ! test -e "$SRC/SConstruct"; then
  mkdir -p "$SRC"
  curl -fLsS --retry 2 "https://codeload.github.com/godotengine/godot/tar.gz/$HASH" -o "$W/source.tgz"
  tar -xzf "$W/source.tgz" -C "$SRC" --strip-components 1
fi
# 提交号：源码包没有 .git，不写的话预烘焙着色器全部对不上（同 iOS、Mac 模板）
mkdir -p "$SRC/.git" && echo $HASH > "$SRC/.git/HEAD"
cd "$SRC"
VK=drivers/vulkan/rendering_device_driver_vulkan
if ! grep -q "powervr_rogue_shader_crash_workaround_mutex" $VK.cpp; then
  patch -p1 < "$ROOT/pipeline/engine_android/powervr-shader-lock-123614.patch"
fi
# 逐处核对：识别显卡 1 处、加锁解锁各 4 处、头文件声明（漏掉识别那处的话锁永远不开，编得过也没用）
test "$(grep -c "powervr_rogue_shader_crash_workaround_mutex = memnew" $VK.cpp)" = 1
test "$(grep -cE "^[[:space:]]+POWERVR_ROGUE_SHADER_CRASH_WORKAROUND_MUTEX_LOCK$" $VK.cpp)" = 4
test "$(grep -cE "^[[:space:]]+POWERVR_ROGUE_SHADER_CRASH_WORKAROUND_MUTEX_UNLOCK$" $VK.cpp)" = 4
grep -q "powervr_rogue_shader_crash_workaround_mutex = nullptr" $VK.h
test -f thirdparty/swappy-frame-pacing/arm64-v8a/libswappy_static.a || python3 misc/scripts/install_swappy_android.py
scons platform=android target=template_release arch=arm64 production=yes module_mono_enabled=yes -j"${JOBS:-$(sysctl -n hw.ncpu)}" > "$W/build.log" 2>&1
SO=platform/android/java/lib/libs/release/arm64-v8a/libgodot_android.so
test "$(strings "$SO" | grep -c $HASH)" -gt 0
test "$(strings "$SO" | grep -ci swappy)" -gt 0
rm -rf "$W/tpl" && mkdir -p "$W/tpl/lib/arm64-v8a" && cp "$SO" "$W/tpl/lib/arm64-v8a/"
"$(ls -d "$ANDROID_HOME"/ndk/29.*/toolchains/llvm/prebuilt/*/bin/llvm-strip | tail -1)" --strip-unneeded "$W/tpl/lib/arm64-v8a/libgodot_android.so"
candidate="$W/android-kys.$$.apk"
cp "$OFFICIAL" "$candidate"
(cd "$W/tpl" && zip -q -X "$candidate" lib/arm64-v8a/libgodot_android.so)
unzip -tq "$candidate"
mv -f "$candidate" "$W/android-kys.apk"
shasum -a 256 "$W/android-kys.apk"
echo "OK $W/android-kys.apk"

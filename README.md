# 金庸群侠小传

《金庸群侠传》的爱好者高清重制，Godot 4.7.2 工程。原版和「苍龙逐日」两套剧情，场景、人物、战斗全部重做成实时光影的 3D 画面，能在 iPhone、iPad、安卓、Mac、Windows 和 Linux 上玩。

*A fan-made HD remake of the DOS classic "Heroes of Jin Yong" in Godot 4.7.2. This repository holds the code only.*

> 非商业的爱好者作品，与原作的权利人无关。仓库里没有原版的数据、台词、图片和音乐，也没有我们重做的素材。

## 只想编出游戏

除了这个仓库，还要两个「源码用」的包，都解压到仓库根目录（和 `game/` 同一层，直接合并）：

| 包 | 内容 |
|---|---|
| `金庸群侠小传-美术资源包-源码用.zip` | 字体、图标、启动画、片头 |
| `金庸群侠小传-游戏资源包-源码用.zip` | 两套剧情的脚本、台词和数据 |

然后：

```bash
tools/export_app.sh macos      # 或 windows、linux、android
```

产物在 `build/`。需要 Godot 4.7.2 和它的导出模板；程序不在默认位置时用 `GODOT=<路径>` 指定。iPhone 版用 `ios`，会生成 Xcode 工程，签名填你自己的。

## 运行时的资源包

编出来的只是 App。场景、人物、音乐这些大件在两个 `.pck` 里，和 App 放在同一个位置就行，不用合并也不用改名：

| 设备 | 美术包 | 游戏包 |
|---|---|---|
| iPhone、iPad、安卓、苹果芯片的 Mac | `…美术资源包-手机-v1.1.0.pck` | `…游戏资源包-手机-v1.1.0.pck` |
| Windows、Linux、Intel 芯片的 Mac | `…美术资源包-电脑-v1.1.0.pck` | `…游戏资源包-电脑-v1.1.0.pck` |

美术包下载地址：待补。

## 代码在哪

| 目录 | 内容 |
|---|---|
| `game/core` | 规则内核：事件、战斗、存档、地图，照 [kys-cpp](https://github.com/scarsty/kys-cpp) 改写成 GDScript |
| `game/core/tools` | 把 kys-cpp 的剧情脚本和数据转成本工程格式的工具 |
| `game/world`、`game/world_dragon` | 两套剧情的场景，每个场景一个目录 |
| `game/v2` | 场景加载、分区显示和着色器 |
| `game/combat` | 战斗演出 |
| `game/play` | 界面、剧情演出、大地图、物品、任务 |
| `game/launcher` | 启动页，找资源包并挂上 |
| `game/addons/kys_export` | 导出插件，决定哪些进 App、哪些进资源包 |
| `pipeline/engine_*` | 我们给 Godot 引擎打的补丁和编译脚本 |

发布版用的是打过补丁的引擎；用官方导出模板也能编，只是少了几项手机上的修复（iOS 第三方键盘、部分安卓显卡的闪退等）。

画图、建模用的流水线脚本依赖大量没有公开的中间文件，没有放进来。

## 许可

见 [LICENSE](LICENSE)：BSD 3-Clause，外加 kys-cpp 的附加条款——**用于金庸武侠题材的游戏，严禁任何形式的牟利**。

金庸小说与《金庸群侠传》的相关权利归各自的权利人所有。字体是霞鹜文楷 TC（SIL OFL 1.1）。

## 致谢

[kys-cpp](https://github.com/scarsty/kys-cpp) 和 kys-pascal 的作者们，「苍龙逐日」的作者，[Godot Engine](https://godotengine.org)，[霞鹜文楷](https://github.com/lxgw/LxgwWenkaiTC)，以及每一位试玩和反馈的朋友。

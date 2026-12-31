# 金庸群侠小传

《金庸群侠传》的爱好者高清重制，Godot 4.7.2 工程。原版和「苍龙逐日」两套剧情，场景、人物、战斗全部重做成实时光影的 3D 画面，能在 iPhone、iPad、安卓、Mac、Windows 和 Linux 上玩。

*A fan-made HD remake of the DOS classic "Heroes of Jin Yong" in Godot 4.7.2. This repository holds the code only.*

> 非商业的爱好者作品，与原作的权利人无关。仓库里没有原版的数据、台词、图片和音乐，也没有我们重做的素材。

## 下载资源包

仓库里只有代码。要玩起来，还需要资源包。**先看自己的设备，对应的两个都要**：

<!-- 网盘地址：把下面表格里的「待填」换成 [下载](链接) 提取码 xxxx -->
 百度网盘 | 夸克网盘 |
|---|---|
| https://pan.baidu.com/s/1gRqihoI2OY-FO9Y12COtVg?pwd=pn94 | https://pan.quark.cn/s/c2ef59ec6bf9 |

- **美术资源包**：我们重做的场景、人物、战斗画面、配乐。
- **游戏资源包**：原版和「苍龙逐日」的数据、剧情和台词，版权归原作的权利人。

## 怎么用

**1. 装好游戏。** 以前装过 App 的直接用；没装过的，按下面「编译」自己编一个。

**2. 把两个 `.pck` 放到同一个位置。** 不用解压、合并，也不用改名：

| 设备 | 放哪 |
|---|---|
| iPhone、iPad | 「文件」App → 我的 iPhone（iPad）→ 金庸群侠小传 |
| iPhone、iPad（LiveContainer） | 「文件」App → 我的 iPhone（iPad）→ LiveContainer → Data → Application → 该游戏的数据目录 → `Documents`（直接放这一层，不要再建「金庸群侠小传」子文件夹） |
| 安卓 | 手机的「下载」文件夹，再按游戏提示允许读取 |
| Mac | 和 `金庸群侠小传.app` 同一个文件夹；App 要先从「下载」里移出来 |
| Windows、Linux | 和游戏程序同一个文件夹 |

用 LiveContainer 运行时，也可在游戏启动页点「打開「檔案」App」直接跳到实际读取的 `Documents` 目录。鸿蒙版一次只能选一个包，拆开的两个没有在鸿蒙上测过。

**3. 打开游戏。** 它会自己认出来，直接进标题。少放一个，会进不去或画面出错，回头检查是不是两个都在。

以前下过整个资源包（`金庸群侠小传-资源包-…-v1.1.0.pck`）的，里面已经包含这两部分，不用再下。

## 编译

需要 Godot 4.7.2 和它的导出模板。把上面两个「源码用」的包解压到仓库根目录（和 `game/` 同一层，直接合并），然后：

```bash
tools/export_app.sh macos      # 或 windows、linux、android
```

产物在 `build/`，再按「怎么用」第 2 步配上两个 `.pck`。Godot 不在默认位置时，用 `GODOT=<路径>` 指定。iPhone 版用 `ios`，会生成 Xcode 工程，签名填你自己的。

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

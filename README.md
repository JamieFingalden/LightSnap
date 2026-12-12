# 轻截 LightSnap

轻截是一个 macOS 菜单栏工具。截完图可以原地标注，把参考图贴在其他窗口上方，或把整页滚动内容存成一张图。录制操作后，可以选择哪些点击需要放大，再导出 MP4 或 GIF。

**[下载最新版 · GitHub Releases](https://github.com/JamieFingalden/LightSnap/releases/latest)** · Apple Silicon · macOS 14 或更新版本

## [观看完整使用演示（1 分 33 秒 · MP4）](docs/demos/lightsnap-tour.mp4?raw=true)

[![轻截使用演示精选，点击查看完整版。框选骑行路线、标注集合时间、固定贴图、拼接长图，再录制窗口并调整点击放大效果。](docs/demos/lightsnap-tour.gif)](docs/demos/lightsnap-tour.mp4?raw=true)

从一张骑行路线卡片开始，跟着中文字幕和快捷键提示操作。视频用[骑行示例页](docs/demos/route-planner.html)和模拟光标演示操作，片尾展示轻截实际导出的效果。

| 00:00 截图标注 | 00:17 桌面贴图 | 00:29 滚动长截图 |
| --- | --- | --- |
| 00:46 窗口录屏 | 01:07 调整与导出 | 01:23 导出效果 |

## 截图即标注

按 **⌃1** 框选区域，选区会留在原位。拖动边缘调整大小，用箭头、矩形、椭圆、直线或文字圈出重点。按 **⌘C** 复制，或按 **⌘S** 保存为 PNG 或 JPEG。也可以从菜单栏截取指定窗口或当前屏幕。

![截图选区和浮动标注工具栏](docs/ui-preview.png)

## 把参考图贴在桌面上

标注时按 **⌘T**，把截图和标注一起固定在其他窗口上方。切换应用后仍能参照这张图。可以同时贴多张，拖动位置、用鼠标滚轮缩放、双击关闭。

![缩小后的桌面贴图](docs/pin-preview.png)

## 滚动内容截成一张长图

按 **⌃2** 框选网页或文档的内容区，缓慢向下滚动，再按一次 **⌃2** 结束。轻截会把滚过的内容拼成一张图，供你标注、复制或保存。框选时避开固定导航、悬浮控件和滚动条。出现重叠提示时，先停住，必要时回滚到上次截到的位置。

## 录制屏幕、窗口或区域

从菜单栏打开「录屏…」或按 **⌃3**，选择要录的范围。按需开启系统声音、麦克风、摄像头和倒计时。录制中按 **⌃4** 暂停或继续，按 **⌃3** 结束并进入预览。

## 调整放大片段并导出

轻截会根据点击自动生成放大片段。在预览下方单击片段即可保留或跳过，拖动边缘可微调起止。还可以设置点击动效、鼠标平滑、画布比例、背景和留白。导出 MP4（最高 **4K / 60 fps**），或导出最长 **30 秒**的无声 GIF。

![录屏效果对比，依次展示原片、带自动放大及点击动效的成片，以及并排慢放](docs/recording-demo.gif)

上方演示使用合成画面和点击轨迹，成片由 LightSnap 的导出器生成。[下载 MP4](docs/recording-demo.mp4?raw=true)

原片、光标数据和样式保存在本机「桌面 / LightSnap」。从菜单栏选「打开已有录屏…」，选择原片文件夹或其中的 `recording.json`，就能继续调整和导出。

录屏选项、文件结构和验证方法见[录屏说明](docs/recording.md)。

## 安装与权限

1. 在 [GitHub 最新 Release](https://github.com/JamieFingalden/LightSnap/releases/latest) 的 Assets 中下载 `LightSnap-<版本>-arm64.dmg`。随附的 `.sha256` 文件可用于校验下载。
2. 打开 DMG，将 `LightSnap.app` 拖入「应用程序」，启动后从菜单栏进入截图或录屏。安装包采用临时签名，未经 Apple 公证，首次打开可能需要在系统设置的「隐私与安全性」中确认。
3. 在「系统设置 → 隐私与安全性 → 屏幕与系统音频录制」里允许轻截，按系统提示退出并重新打开。更新后若旧授权失效，移除列表中的旧条目，重新添加「应用程序」里的轻截并开启权限，再重启应用。

辅助功能权限用于识别窗口内的控件、贴图的触控板捏合缩放及录屏快捷键提示。可从轻截「设置 → 设置元素定位权限」前往系统设置。没有这项权限时仍可定位窗口、手动框选、用滚轮缩放贴图和录屏。麦克风和摄像头仅在启用对应来源时请求权限。

## 默认快捷键

| 操作 | 快捷键 |
| --- | --- |
| 区域截图 | Control + 1 |
| 开始或结束长截图 | Control + 2 |
| 打开录屏或结束录制 | Control + 3 |
| 暂停或继续录屏 | Control + 4 |
| 截图标注时贴图 | Command + T |
| 复制截图 / 保存截图 | Command + C / Command + S |
| 撤销 / 重做 | Command + Z / Shift + Command + Z |
| 取消截图或标注 | Escape |

全局快捷键可在菜单栏「设置」中修改。截图时，悬停可定位窗口或控件，单击确认，拖动可手动框选，普通截图按空格可选取鼠标所在的屏幕。

## 从源码构建

在 Apple Silicon Mac 上使用 Swift 6 工具链（Xcode 16 或更新版本）。

```sh
zsh scripts/build.sh
open dist/LightSnap.app
```

构建脚本生成 ARM64 应用，默认采用临时签名。已有代码签名证书时，可通过 `LIGHTSNAP_SIGN_IDENTITY` 复用同一签名身份。本地重新构建后若权限失效，在系统设置中重新添加当前的 `dist/LightSnap.app`。

```sh
open dist/LightSnap.app --args --demo
swift test -c release --disable-sandbox
zsh scripts/check-pin.sh
zsh scripts/check-selection.sh
zsh scripts/check-recording.sh
zsh scripts/package-dmg.sh
```

`--demo` 打开内置测试图，可在无需屏幕录制权限的情况下试用标注。录屏检查使用合成视频、音频和操作数据，输出在 `.build/recording-check/`。打包脚本将 DMG 和校验文件写入 `dist/`。

## 许可证

[MIT](LICENSE)

# 轻截 LightSnap

轻截是一款 macOS 菜单栏工具，支持截图标注、桌面贴图、滚动长截图和录屏。录制后可以挑选要放大的点击，调整画面，再导出 MP4 或 GIF。

**[下载最新版](https://github.com/JamieFingalden/LightSnap/releases/latest)** · **[观看完整演示（1 分 33 秒 · MP4）](docs/demos/lightsnap-tour.mp4?raw=true)** · Apple Silicon · macOS 14 或更新版本

## 截图即标注

按 **⌃1** 框选区域，拖动边缘调整范围。也可以从菜单栏截取指定窗口或当前屏幕。

用箭头指向重点，或用矩形、椭圆、直线和文字补充说明。输入文字后按 **⌘↩** 完成。按 **⌘C** 复制截图，或按 **⌘S** 保存为 PNG 或 JPEG。

![框选骑行路线卡片，拖动手柄调整范围，用箭头和文字标出九点集合](docs/demos/annotate.gif)

## 把参考图贴在桌面上

标注时按 **⌘T**，把截图和标注一起固定在其他窗口上方。切换应用后仍能参照这张图。可以同时贴多张，拖动位置、用鼠标滚轮缩放、双击关闭。

![把路线卡片缩小并拖到右上角，向下滚动网页时仍能看到集合时间](docs/demos/pin.gif)

## 滚动内容截成一张长图

按 **⌃2** 框选正文，避开固定导航和滚动条。缓慢向下滚动，工具条会显示已截取的高度。再按 **⌃2** 完成拼接，即可标注、复制或保存整张长图。

![缓慢滚动骑行计划，把从海湾码头到海湾站的六个站点拼成一张长图](docs/demos/long-capture.gif)

如果提示无法确认重叠，先停住，必要时回滚到上次截到的位置。

## 录制屏幕、窗口或区域

按 **⌃3** 选择屏幕、窗口或区域，按需开启系统声音、麦克风、摄像头和倒计时。点击「开始录制」后，按 **⌃4** 暂停或继续，按 **⌃3** 结束录制并进入预览。

![选择骑行计划窗口，录制查看路线和补给清单的操作，中途暂停并继续](docs/demos/record.gif)

## 调整放大片段并导出

轻截会根据点击生成放大片段。单击时间轴上的片段可跳过或恢复放大，拖动边缘可调整起止时间。下图跳过了第一次点击，只在打开「补给清单」时放大画面。

![跳过第一段放大，拖长第二段并导出 MP4，对比两次点击的效果](docs/demos/zoom-export.gif)

在右侧调整画布比例、背景、留白、鼠标平滑和点击动效。点击「导出 MP4」可导出最高 **4K / 60 fps** 的视频，也可从「…」菜单导出最长 **30 秒**的无声 GIF。

原片、光标数据和样式保存在本机「桌面 / LightSnap」。从菜单栏选「打开已有录屏…」，选择原片文件夹或其中的 `recording.json`，就能继续调整和导出。详见[录屏说明](docs/recording.md)。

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

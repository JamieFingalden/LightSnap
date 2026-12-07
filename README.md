# 轻截 LightSnap

在 Mac 上截一张图，就地圈重点、加文字或贴到桌面。录一段操作，预览自动放大和光标效果，再导出成可分享的 MP4 或 GIF。

**[下载最新版 · GitHub Releases](https://github.com/JamieFingalden/LightSnap/releases/latest)** · Apple Silicon · macOS 14 或更新版本

![LightSnap 录屏效果演示，依次播放原片、带自动放大和点击动效的成片，以及并排慢放对比](docs/recording-demo.gif)

同一段测试画面的原片与 LightSnap 成片，最后并排慢放，方便看清点击后的放大和光标效果。画面与点击轨迹是合成输入，成片由 LightSnap 的录屏检查调用实际导出器生成。[下载 MP4](docs/recording-demo.mp4?raw=true)

## 截图、标注与贴图

- **截图即标注**。从菜单栏或快捷键框选区域，也可选窗口或当前屏幕。选区留在原位，可以继续拖动和调整大小，直接加箭头、矩形、椭圆、直线或文字。按 ⌘C 复制，按 ⌘S 保存为 PNG 或 JPEG。
- **把图留在桌面**。标注时按 ⌘T，把图片连同标注固定在桌面。可以同时保留多张，拖动位置、用滚轮缩放，双击关闭。
- **滚动内容截成一张**。框选纵向滚动区域后，缓慢向下滚动并结束采集，再进入标注。选区尽量避开固定导航栏、悬浮控件和滚动条。遇到无法确认的重叠，轻截会提示回滚并保留已经拼好的部分。

| 截图标注 | 桌面贴图 |
| --- | --- |
| ![轻截截图选区与浮动标注工具栏](docs/ui-preview.png) | ![轻截桌面贴图缩小后的界面](docs/pin-preview.png) |

## 录屏、预览与导出

1. **录制**。从菜单栏打开「录屏…」，选择屏幕、窗口或区域，按需启用系统声音、麦克风、摄像头和倒计时。录制中可暂停、继续或结束。
2. **预览**。录完直接播放。自动放大会突出点击位置，可调整光标大小、移动平滑度和点击圆环，也可调整背景、留白、画布比例和音量。
3. **导出或稍后继续**。导出 MP4（最高 4K / 60 fps）或最长 30 秒的无声 GIF。原片、光标数据与样式保存在本机「桌面 / LightSnap」。关闭预览后，从「打开已有录屏」选择原片文件夹或其中的 `recording.json`，即可重新调整和导出。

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

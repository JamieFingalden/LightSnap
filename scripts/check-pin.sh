#!/bin/zsh
set -euo pipefail
PROJECT_DIR="${0:A:h:h}"
export CLANG_MODULE_CACHE_PATH="${PROJECT_DIR}/.build/clang-cache"
export SWIFTPM_MODULECACHE_OVERRIDE="${PROJECT_DIR}/.build/swift-cache"
# --show-bin-path 不触发编译，全新检出的环境必须先真正构建出模块。
swift build --package-path "${PROJECT_DIR}" -c release --arch arm64 --disable-sandbox
BIN_DIR="$(swift build --package-path "${PROJECT_DIR}" -c release --arch arm64 --show-bin-path)"
# 新旧 SwiftPM 产物布局：模块可能在 Modules/ 或产物目录本身，CaptureCore 可能是逐文件对象或单个 CaptureCore.o。
MODULE_DIR="${BIN_DIR}/Modules"; [[ -d "${MODULE_DIR}" ]] || MODULE_DIR="${BIN_DIR}"
CORE_OBJECTS=("${BIN_DIR}"/CaptureCore.build/*.swift.o(N)); (( ${#CORE_OBJECTS} )) || CORE_OBJECTS=("${BIN_DIR}/CaptureCore.o")
cat > "${PROJECT_DIR}/.build/PinWindowCheck.swift" <<'SWIFT'
import AppKit
import CaptureCore

@main
struct PinWindowCheck {
    @MainActor
    static func main() throws {
        NSApplication.shared.setActivationPolicy(.accessory)
        let context = try ImageCodec.context(width: 600, height: 400)
        let controller = PinnedImageWindow(image: context.makeImage()!, frame: CGRect(x: 100, y: 100, width: 602, height: 402))
        let window = controller.window!
        let content = window.contentView!
        let scroll = content.subviews.compactMap { $0 as? NSScrollView }.first!
        let imageView = scroll.documentView!
        let originalSize = window.frame.size
        let zoomOut = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0,
                                      windowNumber: window.windowNumber, context: nil, characters: "-", charactersIgnoringModifiers: "-", isARepeat: false, keyCode: 27)!
        for _ in 0..<3 {
            precondition(imageView.performKeyEquivalent(with: zoomOut), "缩小快捷键未响应")
            let imageBounds = imageView.convert(imageView.bounds, to: content)
            precondition(window.frame.width < originalSize.width, "缩小图片后窗口仍保留原宽度")
            precondition(abs(window.frame.width - imageBounds.width - 2) <= 1, "贴图左右仍有多余外框：窗口 \(window.frame.width)，图片 \(imageBounds.width)")
            precondition(abs(window.frame.height - imageBounds.height - 2) <= 1, "贴图上下仍有多余外框：窗口 \(window.frame.height)，图片 \(imageBounds.height)")
            precondition(window.screen!.visibleFrame.insetBy(dx: -1, dy: -1).contains(window.frame), "贴图超出屏幕可用范围")
        }
        let zoomIn = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0,
                                     windowNumber: window.windowNumber, context: nil, characters: "=", charactersIgnoringModifiers: "=", isARepeat: false, keyCode: 24)!
        for _ in 0..<20 { _ = imageView.performKeyEquivalent(with: zoomIn) }
        precondition(window.screen!.visibleFrame.insetBy(dx: -1, dy: -1).contains(window.frame), "放大后的贴图超出屏幕可用范围")
        for _ in 0..<20 { _ = imageView.performKeyEquivalent(with: zoomOut) }
        let beforeWheel = window.frame.size
        // 鼠标滚轮：向前推为放大，反向为缩小；带 ⌥ 时交给滚动视图。
        func wheel(_ delta: Int32, flags: CGEventFlags = [], units: CGScrollEventUnit = .line) -> NSEvent {
            let cg = CGEvent(scrollWheelEvent2Source: nil, units: units, wheelCount: 1, wheel1: delta, wheel2: 0, wheel3: 0)!
            cg.flags = flags
            return NSEvent(cgEvent: cg)!
        }
        let up = wheel(3)
        let physicalUp = up.isDirectionInvertedFromDevice ? -up.scrollingDeltaY : up.scrollingDeltaY
        window.sendEvent(physicalUp > 0 ? up : wheel(-3))
        precondition(window.frame.width > beforeWheel.width, "滚轮向前推未放大贴图")
        window.sendEvent(physicalUp > 0 ? wheel(-3) : up)
        precondition(abs(window.frame.width - beforeWheel.width) <= 1, "滚轮反向未恢复大小")
        window.sendEvent(wheel(3, flags: .maskAlternate))
        precondition(abs(window.frame.width - beforeWheel.width) <= 1, "⌥ + 滚轮不应缩放")
        var imageBounds = imageView.convert(imageView.bounds, to: content)
        precondition(abs(window.frame.width - imageBounds.width - 2) <= 1 && abs(window.frame.height - imageBounds.height - 2) <= 1, "滚轮缩放后边框未贴合图片")
        // 从窗口分发像素滚动，普通贴图可直接缩放，长图按住 ⌘ 才缩放。
        let swipe = wheel(40, units: .pixel)
        precondition(swipe.hasPreciseScrollingDeltas, "未生成触控板滚动事件")
        let delta: Int32 = swipe.isDirectionInvertedFromDevice ? -40 : 40
        window.sendEvent(wheel(delta, units: .pixel))
        precondition(window.frame.width > beforeWheel.width, "双指上滑未放大贴图")
        window.sendEvent(wheel(-delta, units: .pixel))
        precondition(window.frame.size == beforeWheel, "双指下滑未恢复大小")
        let tallImage = try ImageCodec.context(width: 100, height: 4000).makeImage()!
        let tall = PinnedImageWindow(image: tallImage, frame: CGRect(x: 100, y: 100, width: 302, height: 402))
        let tallWindow = tall.window!
        let originalWidth = tallWindow.frame.width
        tallWindow.sendEvent(swipe)
        precondition(tallWindow.frame.width == originalWidth, "长图双指浏览不应缩放")
        tallWindow.sendEvent(wheel(delta, flags: .maskCommand, units: .pixel))
        precondition(tallWindow.frame.width > originalWidth, "长图 ⌘ 双指滑动未缩放")
        tall.close()
        // 捏合：用系统手势字段合成事件，验证窗口分发、连续增量与去重。
        func pinch(_ zoom: Double, timestamp: Int64, phase: Int64 = 2) -> NSEvent {
            let cg = CGEvent(source: nil)!
            cg.type = CGEventType(rawValue: 29)!
            cg.location = CGPoint(x: window.frame.midX, y: NSScreen.screens[0].frame.height - window.frame.midY)
            cg.timestamp = CGEventTimestamp(timestamp)
            cg.setIntegerValueField(CGEventField(rawValue: 110)!, value: 8)
            cg.setIntegerValueField(CGEventField(rawValue: 132)!, value: phase)
            cg.setDoubleValueField(CGEventField(rawValue: 113)!, value: zoom)
            return NSEvent(cgEvent: cg)!
        }
        let grow = pinch(0.5, timestamp: 1_000_000_000)
        precondition(grow.type == .magnify && abs(grow.magnification - 0.5) < 0.001, "合成捏合事件未被识别为 magnify")
        window.sendEvent(pinch(0, timestamp: 900_000_000, phase: 1))
        window.sendEvent(grow)
        precondition(window.frame.width > beforeWheel.width * 1.4, "捏合未放大贴图：\(window.frame.width) vs \(beforeWheel.width)")
        let afterPinch = window.frame.width
        controller.handleMagnify(grow)
        precondition(abs(window.frame.width - afterPinch) <= 1, "同一捏合事件被重复应用")
        window.sendEvent(pinch(-0.25, timestamp: 1_500_000_000))
        window.sendEvent(pinch(-0.25, timestamp: 2_000_000_000))
        window.sendEvent(pinch(0, timestamp: 2_100_000_000, phase: 4))
        precondition(abs(window.frame.width - beforeWheel.width) <= 1, "捏合缩小后未恢复：\(window.frame.width) vs \(beforeWheel.width)")
        imageBounds = imageView.convert(imageView.bounds, to: content)
        precondition(abs(window.frame.width - imageBounds.width - 2) <= 1, "捏合后边框未贴合图片")
        precondition(window.screen!.visibleFrame.insetBy(dx: -1, dy: -1).contains(window.frame), "捏合后的贴图超出屏幕可用范围")
        // 捏合没有绑定贴图窗口时，应用内监听也应按事件坐标找到贴图。
        controller.present()
        let beforeLocal = window.frame.width
        NSApp.sendEvent(pinch(0.2, timestamp: 3_000_000_000, phase: 1))
        let localWidth = window.frame.width
        NSApp.sendEvent(pinch(-0.2, timestamp: 3_100_000_000, phase: 4))
        precondition(localWidth > beforeLocal && window.frame.width == beforeLocal, "应用内捏合未按光标位置转发")
        // 后台捏合：轻截不在前台时，事件 tap 应把落在贴图上的捏合转发给贴图。需要终端已有辅助功能或输入监控权限。
        if CGPreflightListenEventAccess() || AXIsProcessTrusted() {
            precondition(PinGestureTap.isActive, "有权限时未安装手势 tap")
            let screenHeight = NSScreen.screens[0].frame.height
            let point = CGPoint(x: window.frame.midX, y: screenHeight - window.frame.midY)
            let mouse = NSEvent.mouseLocation
            CGWarpMouseCursorPosition(point)
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
            let beforeTap = window.frame.width
            for (phase, zoom) in [(1, 0.2), (2, 0.2), (4, 0.0)] {
                let cg = CGEvent(source: nil)!
                cg.type = CGEventType(rawValue: 29)!
                cg.location = point
                cg.setIntegerValueField(CGEventField(rawValue: 110)!, value: 8)
                cg.setIntegerValueField(CGEventField(rawValue: 132)!, value: Int64(phase))
                cg.setDoubleValueField(CGEventField(rawValue: 113)!, value: zoom)
                cg.post(tap: .cghidEventTap)
            }
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.8))
            CGWarpMouseCursorPosition(CGPoint(x: mouse.x, y: screenHeight - mouse.y))
            precondition(NSRunningApplication.current.isActive == false || NSWorkspace.shared.frontmostApplication?.processIdentifier != getpid(), "检查进程不应成为前台应用")
            precondition(window.frame.width > beforeTap * 1.3, "后台捏合未经事件 tap 转发到贴图：\(window.frame.width) vs \(beforeTap)")
            print("后台捏合转发检查通过。")
        } else {
            print("终端没有辅助功能或输入监控权限，跳过后台捏合转发检查。")
        }
        precondition(content.subviews.allSatisfy { !($0 is NSButton) }, "贴图不应保留关闭按钮")
        var closed = false
        controller.onClose = { closed = true }
        let doubleClick = NSEvent.mouseEvent(with: .leftMouseDown, location: .zero, modifierFlags: [], timestamp: 0,
                                            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 2, pressure: 1)!
        imageView.mouseDown(with: doubleClick)
        precondition(closed, "双击未关闭贴图")

        let menuController = PinnedImageWindow(image: context.makeImage()!, frame: CGRect(x: 100, y: 100, width: 602, height: 402))
        let menuScroll = menuController.window!.contentView!.subviews.compactMap { $0 as? NSScrollView }.first!
        let closeItem = menuScroll.documentView!.menu!.items.first { $0.title == "关闭该贴图" }!
        closed = false
        menuController.onClose = { closed = true }
        NSApp.sendAction(closeItem.action!, to: closeItem.target, from: closeItem)
        precondition(closed, "菜单未关闭贴图")
        print("贴图检查通过：快捷键、滚轮、双指滑动、长图浏览、捏合缩放、屏幕边界、双击关闭、菜单关闭。")
    }
}
SWIFT
swiftc -swift-version 5 -target arm64-apple-macosx14.0 -parse-as-library \
    -module-cache-path "${CLANG_MODULE_CACHE_PATH}" -I "${MODULE_DIR}" \
    "${PROJECT_DIR}/Sources/LightSnap/CaptureService.swift" \
    "${PROJECT_DIR}/Sources/LightSnap/ElementLocator.swift" \
    "${PROJECT_DIR}/Sources/LightSnap/FloatingTools.swift" \
    "${PROJECT_DIR}/Sources/LightSnap/PinnedImageWindow.swift" \
    "${PROJECT_DIR}/.build/PinWindowCheck.swift" \
    "${CORE_OBJECTS[@]}" -o "${PROJECT_DIR}/.build/check-pin"
"${PROJECT_DIR}/.build/check-pin"

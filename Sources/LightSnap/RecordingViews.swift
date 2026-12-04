import AppKit
import SwiftUI
import AVKit
import CaptureCore

private enum RecordingPalette {
    static let base = Color(red: 0.085, green: 0.09, blue: 0.11)
    static let panel = Color(red: 0.12, green: 0.125, blue: 0.15)
    static let accent = Color(red: 0.64, green: 0.59, blue: 1)

    static func colors(_ background: RecordingStyle.Background) -> [Color] {
        switch background {
        case .goldenGate: [.init(red: 0.10, green: 0.06, blue: 0.05), .init(red: 1.0, green: 0.62, blue: 0.20)]
        case .tahoe: [.init(red: 0.03, green: 0.10, blue: 0.22), .init(red: 0.45, green: 0.85, blue: 0.95)]
        case .sequoia, .custom: [.init(red: 0.09, green: 0.06, blue: 0.22), .init(red: 0.92, green: 0.35, blue: 0.72)]
        case .bigSur: [.init(red: 0.98, green: 0.60, blue: 0.30), .init(red: 0.30, green: 0.18, blue: 0.55)]
        case .catalina: [.init(red: 0.88, green: 0.52, blue: 0.35), .init(red: 0.02, green: 0.07, blue: 0.17)]
        case .sonoma: [.init(red: 0.22, green: 0.03, blue: 0.10), .init(red: 1.0, green: 0.45, blue: 0.30)]
        case .monterey: [.init(red: 0.05, green: 0.07, blue: 0.18), .init(red: 0.20, green: 0.80, blue: 0.78)]
        case .white: [.white, .white]
        case .black: [.black, .black]
        }
    }
}

struct RecordingSetupView: View {
    @ObservedObject var model: RecordingController

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "record.circle").font(.system(size: 27)).foregroundStyle(RecordingPalette.accent)
                    .frame(width: 48, height: 48).background(RecordingPalette.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
                VStack(alignment: .leading, spacing: 5) {
                    Text("录下一段精彩操作").font(.system(size: 21, weight: .semibold))
                    Text("自动缩放、平滑鼠标，录完即可导出。").font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Spacer()
                Button { Task { await model.refreshSources() } } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.borderless).help("刷新录制来源").accessibilityLabel("刷新录制来源").disabled(model.loading || model.isBusy)
            }
            .padding(.top, 42).padding(.horizontal, 26).padding(.bottom, 22)
            VStack(alignment: .leading, spacing: 14) {
                Picker("录制范围", selection: $model.options.sourceKind) {
                    Label("屏幕", systemImage: "display").tag(0)
                    Label("窗口", systemImage: "macwindow").tag(1)
                    Label("区域", systemImage: "viewfinder").tag(2)
                }.pickerStyle(.segmented).labelsHidden()
                sourcePicker
            }.padding(.horizontal, 26).padding(.bottom, 18).disabled(model.isBusy)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    sourcePreview
                    VStack(spacing: 14) {
                        HStack {
                            Label("系统声音", systemImage: "speaker.wave.2")
                            Spacer()
                            Toggle("录制系统声音", isOn: $model.options.systemAudio).labelsHidden().toggleStyle(.switch).controlSize(.small)
                        }
                        Divider().opacity(0.5)
                        HStack {
                            Label("麦克风", systemImage: "mic")
                            Spacer()
                            Picker("麦克风", selection: $model.options.microphoneID) {
                                Text("关闭").tag("")
                                ForEach(model.microphones, id: \.uniqueID) { Text($0.localizedName).tag($0.uniqueID) }
                            }.labelsHidden().frame(maxWidth: 300)
                        }
                        HStack {
                            Label("摄像头", systemImage: "video")
                            Spacer()
                            Picker("摄像头", selection: $model.options.cameraID) {
                                Text("关闭").tag("")
                                ForEach(model.cameras, id: \.uniqueID) { Text($0.localizedName).tag($0.uniqueID) }
                            }.labelsHidden().frame(maxWidth: 300)
                        }
                    }
                    .font(.system(size: 13)).padding(17).background(RecordingPalette.panel, in: RoundedRectangle(cornerRadius: 14))
                    HStack(spacing: 20) {
                        Picker("倒计时", selection: $model.options.countdown) {
                            Text("关闭").tag(0); Text("3 秒").tag(3); Text("5 秒").tag(5)
                        }
                        Picker("帧率", selection: $model.options.frameRate) { Text("30 fps").tag(30); Text("60 fps").tag(60) }
                    }
                    Toggle("记录快捷键", isOn: $model.options.recordShortcuts).font(.system(size: 12))
                        .help("需要辅助功能权限，仅记录 Command 或 Control 组合，不记录正文输入。")
                    if model.options.sourceKind == 0 || model.options.sourceKind == 2 {
                        Toggle("录屏中隐藏桌面图标", isOn: $model.options.hideDesktopIcons).font(.system(size: 12))
                    }
                    if let error = model.error {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(error).font(.system(size: 12)).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
                            if model.permissionPane != nil { Button("打开权限设置", action: model.openPermissions).buttonStyle(.link) }
                        }
                    }
                }.padding(.horizontal, 26).padding(.bottom, 20)
                .disabled(model.isBusy)
            }.scrollIndicators(.hidden)
            VStack(spacing: 11) {
                Button(action: model.start) {
                    HStack(spacing: 8) {
                        Image(systemName: "record.circle.fill")
                        Text(model.options.sourceKind == 2 ? "选择区域并录制" : "开始录制").fontWeight(.semibold)
                    }.frame(maxWidth: .infinity).frame(height: 34)
                }
                .buttonStyle(.borderedProminent).tint(RecordingPalette.accent).controlSize(.large)
                .keyboardShortcut(.defaultAction).disabled(model.isBusy || model.loading || !model.hasSource)
                Text("原片自动保存在「桌面 / LightSnap」").font(.system(size: 11)).foregroundStyle(.secondary)
            }.padding(.horizontal, 26).padding(.bottom, 22).padding(.top, 12)
        }
        .background(RecordingPalette.base).preferredColorScheme(.dark)
        .onChange(of: model.options.sourceKind) { _, _ in model.refreshThumbnail() }
        .onChange(of: model.displayID) { _, _ in model.refreshThumbnail() }
        .onChange(of: model.windowID) { _, _ in model.refreshThumbnail() }
        .onChange(of: model.options.hideDesktopIcons) { _, _ in model.refreshThumbnail() }
    }

    @ViewBuilder private var sourcePicker: some View {
        switch model.options.sourceKind {
        case 0:
            Picker("显示器", selection: $model.displayID) { ForEach(model.displays, id: \.displayID) { Text(model.displayName($0)).tag($0.displayID) } }
        case 1:
            Picker("窗口", selection: $model.windowID) { ForEach(model.windows, id: \.windowID) { Text(model.windowName($0)).tag($0.windowID) } }
        case 2:
            Text("点击开始后框选录制区域，也可单击定位窗口。").font(.system(size: 12)).foregroundStyle(.secondary)
        default:
            EmptyView()
        }
    }

    private var sourcePreview: some View {
        ZStack {
            LinearGradient(colors: [.init(white: 0.17), .init(white: 0.11)], startPoint: .topLeading, endPoint: .bottomTrailing)
            if let image = model.sourceImage, model.options.sourceKind < 2 {
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fit).padding(10)
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "viewfinder").font(.system(size: 32, weight: .light)).foregroundStyle(RecordingPalette.accent)
                    Text(model.options.sourceKind == 2 ? "自由框选，专注想展示的内容" : "选择要录制的画面")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                }
            }
            if model.loading { ProgressView().controlSize(.small) }
        }
        .frame(height: 146).clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.07)))
    }
}

struct RecordingHUDView: View {
    @ObservedObject var model: RecordingController

    var body: some View {
        HStack(spacing: 13) {
            if model.phase == .countdown {
                Text("\(model.countdown)").font(.system(size: 32, weight: .semibold, design: .rounded)).foregroundStyle(RecordingPalette.accent).frame(width: 40)
                Text("即将开始录制").font(.system(size: 14, weight: .medium))
                Spacer()
                Button("取消", action: model.cancelCountdown).buttonStyle(.borderless)
            } else if model.phase == .preparing || model.phase == .finishing {
                ProgressView().controlSize(.small)
                Text(model.phase == .finishing ? "正在保存录屏…" : "正在启动录制…").font(.system(size: 13))
                Spacer()
                if model.phase == .preparing { Button("取消", action: model.cancelCountdown).buttonStyle(.borderless) }
            } else {
                if let session = model.cameraSession { RecordingCameraView(session: session).frame(width: 44, height: 44).clipShape(Circle()) }
                Circle().fill(model.phase == .paused ? Color.orange : Color.red).frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 3) {
                    Text(RecordingController.timeLabel(model.seconds)).font(.system(size: 20, weight: .medium, design: .monospaced))
                    Text(model.phase == .paused ? "已暂停" : "正在录制").font(.system(size: 10)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 2)
                Button(action: model.togglePause) { Image(systemName: model.phase == .paused ? "play.fill" : "pause.fill").frame(width: 28, height: 30) }
                    .buttonStyle(.borderless).help(model.phase == .paused ? "继续录制" : "暂停录制")
                    .accessibilityLabel(model.phase == .paused ? "继续录制" : "暂停录制")
                Button { model.stop() } label: {
                    Image(systemName: "stop.fill").font(.system(size: 15)).foregroundStyle(.white).frame(width: 40, height: 40).background(.red.opacity(0.85), in: RoundedRectangle(cornerRadius: 12))
                }.buttonStyle(.plain).help("结束录屏").accessibilityLabel("结束录屏")
            }
        }
        .padding(.horizontal, 17).frame(height: 76)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(.white.opacity(0.12)))
        .preferredColorScheme(.dark)
    }
}

struct RecordingPreviewView: View {
    @ObservedObject var model: RecordingController

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.4)
            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    ZStack(alignment: .topTrailing) {
                        RecordingPlayerView(player: model.player).aspectRatio(model.videoAspectRatio, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 10)).padding(24)
                        if model.rebuilding {
                            HStack(spacing: 8) { ProgressView().controlSize(.small); Text("更新预览…").font(.system(size: 11)) }
                                .padding(10).background(.regularMaterial, in: Capsule()).padding(32)
                        }
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                    playback
                    if let error = model.error {
                        Text(error).font(.system(size: 12)).foregroundStyle(.orange).textSelection(.enabled).padding(.horizontal, 24).padding(.bottom, 16)
                    } else if !model.message.isEmpty {
                        HStack {
                            Text(model.message).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(2)
                            if model.lastExport != nil {
                                Button("显示文件", action: model.revealExport).buttonStyle(.link)
                                Button("复制", action: model.copyExport).buttonStyle(.link)
                            }
                        }.padding(.horizontal, 24).padding(.bottom, 16)
                    }
                }
                Divider().opacity(0.4)
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        canvasControls
                        if model.document?.manifest.pointers.isEmpty == false { motionControls }
                        if model.document?.manifest.hasCamera == true { cameraControls }
                        audioControls
                        exportControls
                        Button("保存为默认样式", action: model.savePreset).frame(maxWidth: .infinity).controlSize(.large)
                    }.padding(22)
                }.frame(width: 292).background(RecordingPalette.panel).disabled(model.phase == .exporting)
            }
        }
        .background(RecordingPalette.base).preferredColorScheme(.dark).tint(RecordingPalette.accent)
        .onChange(of: model.style) { _, _ in model.refreshPreview() }
    }

    private var header: some View {
        HStack(spacing: 13) {
            Image(systemName: "play.rectangle.fill").font(.system(size: 22)).foregroundStyle(RecordingPalette.accent)
            VStack(alignment: .leading, spacing: 4) {
                Text(model.document?.manifest.title ?? "录屏预览").font(.system(size: 15, weight: .semibold)).lineLimit(1)
                Text("\(RecordingController.timeLabel(model.seconds)) · 原片已自动保存").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer()
            if model.phase == .exporting {
                VStack(alignment: .leading, spacing: 4) {
                    Text("正在导出 \(Int(model.exportProgress * 100))%").font(.system(size: 11)).monospacedDigit()
                    ProgressView(value: model.exportProgress).frame(width: 140)
                }
                Button("取消导出", action: model.cancelExport)
            } else {
                Button("再录一段", action: model.presentSetup)
                Menu {
                    Button("打开原片文件夹", action: model.revealOriginal)
                    Button("导出 GIF（30 秒以内）") { model.export(gif: true) }.disabled(model.seconds > 30)
                    if model.lastExport != nil {
                        Divider()
                        Button("复制导出文件", action: model.copyExport)
                        Button("在访达中显示", action: model.revealExport)
                    }
                } label: { Image(systemName: "ellipsis") }.menuStyle(.borderlessButton).frame(width: 24).accessibilityLabel("更多录屏操作")
                Button { model.export(gif: false) } label: { Label("导出 MP4", systemImage: "square.and.arrow.up") }
                    .buttonStyle(.borderedProminent).controlSize(.large).disabled(model.rebuilding)
            }
        }.padding(.leading, 24).padding(.trailing, 22).padding(.top, 36).padding(.bottom, 18)
    }

    private var playback: some View {
        RecordingTimelineView(model: model)
            .padding(.horizontal, 24)
            .padding(.bottom, 18)
    }

    private var canvasControls: some View {
        RecordingSection("画布", symbol: "rectangle.on.rectangle") {
            Picker("比例", selection: $model.style.aspect) { ForEach(RecordingStyle.Aspect.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
            Text("背景").font(.system(size: 12)).foregroundStyle(.secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: 3), spacing: 9) {
                ForEach(RecordingStyle.Background.allCases.filter { $0 != .custom }, id: \.self) { background in
                    Button { model.style.background = background } label: {
                        RoundedRectangle(cornerRadius: 8).fill(LinearGradient(colors: RecordingPalette.colors(background), startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(height: 38)
                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(model.style.background == background ? RecordingPalette.accent : .white.opacity(0.1), lineWidth: model.style.background == background ? 2 : 1))
                            .overlay { if model.style.background == background { Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(background == .white ? .black : .white) } }
                    }.buttonStyle(.plain).help(background.rawValue).accessibilityLabel("\(background.rawValue)背景")
                }
            }
            Menu {
                Button("选择背景图片…", action: model.chooseBackground)
                Button("使用当前桌面壁纸", action: model.useDesktopWallpaper)
            } label: { Text("背景图片…").font(.system(size: 11)) }.menuStyle(.borderlessButton).frame(maxWidth: .infinity, alignment: .leading)
            RecordingSlider("留白", value: $model.style.padding, range: 0...0.18, label: "\(Int(model.style.padding * 100))%")
            RecordingSlider("圆角", value: $model.style.cornerRadius, range: 0...48, label: "\(Int(model.style.cornerRadius))")
            RecordingSlider("阴影", value: $model.style.shadow, range: 0...0.8, label: "\(Int(model.style.shadow * 100))%")
        }
    }

    private var motionControls: some View {
        RecordingSection("镜头与鼠标", symbol: "cursorarrow.motionlines") {
            Toggle("自动缩放", isOn: $model.style.autoZoom)
            if model.style.autoZoom {
                RecordingSlider("放大倍数", value: $model.style.zoomAmount, range: 1.2...2.5, label: String(format: "%.1f×", model.style.zoomAmount))
                Text(model.zoomSegments.isEmpty
                     ? "未检测到点击放大，可在下方轨道手动添加。"
                     : "已保留 \(model.enabledZoomCount) / \(model.zoomSegments.count) 段，可在下方轨道勾选或拖动微调。")
                    .font(.system(size: 10)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Toggle("平滑鼠标移动", isOn: $model.style.smoothCursor)
            RecordingSlider("鼠标大小", value: $model.style.cursorSize, range: 0...3, label: String(format: "%.1f×", model.style.cursorSize))
            Toggle("闲置时隐藏鼠标", isOn: $model.style.hideIdleCursor)
            Toggle("点击动效", isOn: $model.style.showClicks)
            if model.document?.manifest.shortcuts.isEmpty == false { Toggle("显示快捷键", isOn: $model.style.showShortcuts) }
        }
    }

    private var cameraControls: some View {
        RecordingSection("摄像头", symbol: "video") {
            Toggle("显示摄像头", isOn: $model.style.cameraVisible)
            if model.style.cameraVisible {
                Picker("位置", selection: $model.style.cameraPosition) { ForEach(RecordingStyle.CameraPosition.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
                RecordingSlider("大小", value: $model.style.cameraSize, range: 0.1...0.32, label: "\(Int(model.style.cameraSize * 100))%")
                Toggle("圆形画面", isOn: $model.style.roundCamera)
                Toggle("镜像", isOn: $model.style.mirrorCamera)
            }
        }
    }

    @ViewBuilder private var audioControls: some View {
        if model.document?.manifest.hasSystemAudio == true || model.document?.manifest.hasMicrophone == true {
            RecordingSection("声音", symbol: "waveform") {
                if model.document?.manifest.hasSystemAudio == true { RecordingSlider("系统声音", value: $model.style.systemVolume, range: 0...1, label: "\(Int(model.style.systemVolume * 100))%") }
                if model.document?.manifest.hasMicrophone == true { RecordingSlider("麦克风", value: $model.style.microphoneVolume, range: 0...1, label: "\(Int(model.style.microphoneVolume * 100))%") }
            }
        }
    }

    private var exportControls: some View {
        RecordingSection("导出", symbol: "square.and.arrow.up") {
            Picker("分辨率", selection: $model.style.longEdge) {
                Text("720p").tag(1280); Text("1080p").tag(1920); Text("1440p").tag(2560); Text("4K").tag(3840)
            }
            Picker("帧率", selection: $model.style.frameRate) { Text("30 fps").tag(30); Text("60 fps").tag(60) }
            Text("GIF 使用 960 px / 15 fps，不含声音。").font(.system(size: 10)).foregroundStyle(.secondary)
        }
    }
}

private struct RecordingTimelineView: View {
    private enum TrimEdge { case leading, trailing }
    private struct DragEdit {
        let id: UUID
        let edge: TrimEdge
        var start: Double
        var end: Double
    }

    @ObservedObject var model: RecordingController
    @State private var hoveredSegmentID: UUID?
    @State private var editingSegmentID: UUID?
    @State private var dragEdit: DragEdit?
    @FocusState private var scrubFocused: Bool

    private var duration: Double { max(0.01, model.seconds) }
    private var progress: Double { min(1, max(0, model.position / duration)) }
    private var isScrubDisabled: Bool { model.rebuilding || model.phase == .exporting }

    private func seekStep(large: Bool) -> Double {
        if large { return max(2.0, min(15.0, duration / 8)) }
        return max(0.5, min(5.0, duration / 20))
    }

    private var statusSummary: String {
        if let edit = dragEdit {
            return "\(RecordingController.preciseTimeLabel(edit.start)) – \(RecordingController.preciseTimeLabel(edit.end))"
        }
        if let id = hoveredSegmentID, let segment = model.zoomSegments.first(where: { $0.id == id }) {
            return "\(RecordingController.preciseTimeLabel(segment.start)) – \(RecordingController.preciseTimeLabel(segment.end)) · \(segment.enabled ? "已保留" : "已跳过")"
        }
        return model.zoomSegments.isEmpty ? "暂无放大段" : "放大 \(model.enabledZoomCount)/\(model.zoomSegments.count)"
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                HStack(spacing: 8) {
                    Button(action: model.togglePlayback) {
                        Image(systemName: model.isPlaying ? "pause.fill" : "play.fill").frame(width: 24, height: 24)
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.space, modifiers: [])
                    .accessibilityLabel(model.isPlaying ? "暂停播放" : "播放录屏")
                    .disabled(model.rebuilding || model.phase == .exporting)
                    HStack(spacing: 4) {
                        Text(RecordingController.timeLabel(model.position)).foregroundStyle(.primary)
                        Text("/").foregroundStyle(.tertiary)
                        Text(RecordingController.timeLabel(model.seconds)).foregroundStyle(.secondary)
                    }
                    .font(.system(size: 11, design: .monospaced))
                }
                Spacer(minLength: 8)
                if model.hasZoomTrack {
                    HStack(spacing: 6) {
                        Text(statusSummary)
                            .font(.system(size: 11).monospacedDigit())
                            .foregroundStyle(dragEdit != nil ? RecordingPalette.accent : .secondary)
                            .lineLimit(1)
                        Divider().frame(height: 11).opacity(0.4)
                        actionButton("仅留当前", help: "仅保留播放头所在的放大段，其余跳过",
                                     disabled: model.activeZoomSegmentID == nil, action: model.keepOnlyActiveZoomSegment)
                        actionButton("微调", help: "精确调整当前播放头所在放大段的起止时间",
                                     disabled: model.activeZoomSegmentID == nil) {
                            editingSegmentID = model.activeZoomSegmentID
                        }
                        actionButton("拆分", help: "在播放头位置将放大段一分为二",
                                     disabled: !model.canSplitZoomSegment, action: model.splitZoomSegmentAtPlayhead)
                        actionButton("添加", systemImage: "plus", help: "在当前播放头位置添加一段放大",
                                     disabled: !model.canAddZoomSegment, action: model.addZoomSegmentAtPlayhead)
                        actionButton(model.zoomSegments.isEmpty || model.enabledZoomCount < model.zoomSegments.count ? "全选" : "全不选",
                                     help: model.zoomSegments.isEmpty || model.enabledZoomCount < model.zoomSegments.count ? "保留全部放大段" : "跳过全部放大段",
                                     disabled: model.zoomSegments.isEmpty, action: model.toggleAllZoomSegments)
                        actionButton("重置", help: "恢复根据点击自动识别的放大段",
                                     disabled: !model.isZoomSegmentsModified, action: model.resetZoomSegments)
                    }
                    .disabled(model.phase == .exporting)
                }
            }
            GeometryReader { proxy in
                let width = max(1, proxy.size.width)
                let playheadX = width * progress
                VStack(spacing: 6) {
                    scrubLane(width: width, playheadX: playheadX)
                    if model.hasZoomTrack {
                        zoomLane(width: width, playheadX: playheadX)
                    }
                }
            }
            .frame(height: model.hasZoomTrack ? 58 : 22)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(RecordingPalette.panel, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.white.opacity(0.07)))
        }
    }

    private func actionButton(_ title: String, systemImage: String? = nil, help: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 2) {
                if let systemImage { Image(systemName: systemImage).font(.system(size: 9, weight: .semibold)) }
                Text(title)
            }
            .font(.system(size: 11))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(.white.opacity(disabled ? 0.03 : 0.08), in: RoundedRectangle(cornerRadius: 5))
        }
        .buttonStyle(.plain)
        .foregroundStyle(disabled ? .tertiary : .primary)
        .disabled(disabled)
        .help(help)
    }

    private func scrubLane(width: CGFloat, playheadX: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            Capsule().fill(.white.opacity(0.14)).frame(height: 4)
            Capsule().fill(RecordingPalette.accent).frame(width: max(0, playheadX), height: 4)
            Circle()
                .fill(.white)
                .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                .frame(width: 11, height: 11)
                .offset(x: min(max(0, playheadX - 5.5), max(0, width - 11)))
        }
        .frame(width: width, height: 22, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 5)
                .strokeBorder(RecordingPalette.accent.opacity(scrubFocused ? 0.75 : 0), lineWidth: 1.5)
        )
        .contentShape(Rectangle())
        .focusable(!isScrubDisabled)
        .focused($scrubFocused)
        .onKeyPress(phases: [.down, .repeat]) { press in
            guard !isScrubDisabled else { return .ignored }
            let step = seekStep(large: press.modifiers.contains(.shift))
            switch press.key {
            case .leftArrow:
                model.seek(to: model.position - step)
                return .handled
            case .rightArrow:
                model.seek(to: model.position + step)
                return .handled
            case .home:
                model.seek(to: 0)
                return .handled
            case .end:
                model.seek(to: duration)
                return .handled
            default:
                return .ignored
            }
        }
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    let fraction = min(max(0, value.location.x / width), 1)
                    model.seek(to: fraction * duration)
                }
        )
        .disabled(isScrubDisabled)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("播放进度")
        .accessibilityValue("\(RecordingController.timeLabel(model.position))，共 \(RecordingController.timeLabel(model.seconds))")
        .accessibilityAdjustableAction { direction in
            guard !isScrubDisabled else { return }
            let step = seekStep(large: false)
            switch direction {
            case .increment: model.seek(to: model.position + step)
            case .decrement: model.seek(to: model.position - step)
            @unknown default: break
            }
        }
    }

    private func zoomLane(width: CGFloat, playheadX: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.black.opacity(0.22))
                .frame(width: width, height: 28)
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .named("zoomTrack")) { location in
                    guard !model.rebuilding else { return }
                    let fraction = min(max(0, location.x / width), 1)
                    model.seek(to: fraction * duration)
                }

            ForEach(model.zoomSegments) { segment in
                zoomCapsule(segment: segment, width: width)
            }

            ForEach(Array(model.clickTimes.enumerated()), id: \.offset) { _, clickTime in
                let x = min(max(1.5, width * (clickTime / duration)), max(1.5, width - 1.5))
                Circle()
                    .fill(.white.opacity(0.42))
                    .frame(width: 2.5, height: 2.5)
                    .offset(x: x - 1.25, y: 12)
                    .allowsHitTesting(false)
            }

            if model.zoomSegments.isEmpty {
                Text("暂无放大片段 · 点击「添加」在当前位置创建")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.38))
                    .frame(width: width, height: 28)
                    .allowsHitTesting(false)
            }

            RoundedRectangle(cornerRadius: 1)
                .fill(.white.opacity(0.82))
                .frame(width: 1.5, height: 30)
                .offset(x: min(max(0, playheadX - 0.75), max(0, width - 1.5)))
                .allowsHitTesting(false)
        }
        .frame(width: width, height: 30, alignment: .leading)
        .coordinateSpace(name: "zoomTrack")
        .disabled(model.phase == .exporting)
    }

    @ViewBuilder
    private func zoomCapsule(segment: RecordingZoomSegment, width: CGFloat) -> some View {
        let isDragging = dragEdit?.id == segment.id
        let displayStart = isDragging ? (dragEdit?.start ?? segment.start) : segment.start
        let displayEnd = isDragging ? (dragEdit?.end ?? segment.end) : segment.end
        let rawStartX = width * (displayStart / duration)
        let rawEndX = width * (displayEnd / duration)
        let visualWidth = min(width, max(12, rawEndX - rawStartX))
        let drawWidth = visualWidth > 14 ? visualWidth - 2 : visualWidth
        let centerX = (rawStartX + rawEndX) / 2
        let originX = min(max(0, centerX - visualWidth / 2), max(0, width - visualWidth))
        let drawOriginX = originX + (visualWidth - drawWidth) / 2
        let isHovered = hoveredSegmentID == segment.id
        let showHandles = drawWidth >= 24 || isDragging
        let handleWidth = min(7, max(4, drawWidth / 2))
        let midTime = (segment.start + segment.end) / 2
        let playheadInside = model.position >= segment.start && model.position <= segment.end
        let canSplitAtPlayhead = playheadInside && RecordingZoomEditor.canSplit(at: model.position, in: model.zoomSegments)
        let canSplitAtMid = RecordingZoomEditor.canSplit(at: midTime, in: model.zoomSegments)

        ZStack {
            RoundedRectangle(cornerRadius: 6)
                .fill(segment.enabled
                      ? RecordingPalette.accent.opacity(isHovered || isDragging ? 0.50 : 0.34)
                      : Color.white.opacity(isHovered || isDragging ? 0.12 : 0.05))
                .overlay {
                    if segment.enabled {
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(RecordingPalette.accent.opacity(isHovered || isDragging ? 0.98 : 0.75),
                                          lineWidth: isHovered || isDragging ? 1.5 : 1)
                    } else {
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(.white.opacity(isHovered || isDragging ? 0.45 : 0.24),
                                          style: StrokeStyle(lineWidth: 1, dash: [3, 2.5]))
                    }
                }
                .contentShape(RoundedRectangle(cornerRadius: 6))
                .onTapGesture { model.toggleZoomSegment(id: segment.id) }

            Group {
                if drawWidth >= 74 {
                    HStack(spacing: 3) {
                        Image(systemName: segment.enabled ? "plus.magnifyingglass" : "minus.magnifyingglass")
                            .font(.system(size: 9, weight: .semibold))
                        Text(String(format: "%.1fs", max(0, displayEnd - displayStart)))
                            .font(.system(size: 10, weight: .medium).monospacedDigit())
                    }
                } else if drawWidth >= 28 {
                    Image(systemName: segment.enabled ? "plus.magnifyingglass" : "minus.magnifyingglass")
                        .font(.system(size: 9, weight: .semibold))
                }
            }
            .foregroundStyle(segment.enabled ? .white.opacity(0.95) : .white.opacity(0.38))
            .allowsHitTesting(false)

            if showHandles {
                HStack(spacing: 0) {
                    ZoomTrimHandle(width: handleWidth, emphasized: isHovered || isDragging, enabled: segment.enabled) { x in
                        updateTrim(segment: segment, edge: .leading, locationX: x, width: width)
                    } onEnd: {
                        commitTrim(segmentID: segment.id)
                    } onCancel: {
                        cancelTrim(segmentID: segment.id)
                    }
                    Spacer(minLength: 0)
                    ZoomTrimHandle(width: handleWidth, emphasized: isHovered || isDragging, enabled: segment.enabled) { x in
                        updateTrim(segment: segment, edge: .trailing, locationX: x, width: width)
                    } onEnd: {
                        commitTrim(segmentID: segment.id)
                    } onCancel: {
                        cancelTrim(segmentID: segment.id)
                    }
                }
            }
        }
        .frame(width: drawWidth, height: 22)
        .onHover { hovering in
            if hovering { hoveredSegmentID = segment.id }
            else if hoveredSegmentID == segment.id { hoveredSegmentID = nil }
        }
        .help("\(RecordingController.preciseTimeLabel(displayStart)) – \(RecordingController.preciseTimeLabel(displayEnd)) · \(segment.enabled ? "已保留" : "已跳过")（\(showHandles ? "单击切换，拖动边缘微调，右键更多" : "单击切换，右键或点「微调」调整起止时间")）")
        .accessibilityLabel("放大片段 \(RecordingController.preciseTimeLabel(displayStart)) 到 \(RecordingController.preciseTimeLabel(displayEnd))，\(segment.enabled ? "已保留" : "已跳过")")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { model.toggleZoomSegment(id: segment.id) }
        .accessibilityAction(named: "调整起止时间") { editingSegmentID = segment.id }
        .contextMenu {
            Button(segment.enabled ? "停用此段放大" : "保留此段放大") { model.toggleZoomSegment(id: segment.id) }
            Button("仅保留此段") { model.keepOnlyZoomSegment(id: segment.id) }
            Button("调整起止时间…") { editingSegmentID = segment.id }
            Button("跳到此段预览") { model.previewZoomSegment(id: segment.id) }
            Divider()
            if canSplitAtPlayhead {
                Button("在播放头处拆分") { model.splitZoomSegment(id: segment.id, at: model.position) }
            } else if canSplitAtMid {
                Button("从中间拆分") { model.splitZoomSegment(id: segment.id, at: midTime) }
            }
            Button("删除此段", role: .destructive) { model.deleteZoomSegment(id: segment.id) }
        }
        .popover(isPresented: Binding(
            get: { editingSegmentID == segment.id },
            set: { if !$0, editingSegmentID == segment.id { editingSegmentID = nil } }
        ), arrowEdge: .top) {
            ZoomSegmentBoundaryPopover(model: model, segmentID: segment.id) {
                if editingSegmentID == segment.id { editingSegmentID = nil }
            }
        }
        .padding(.leading, drawOriginX)
    }

    private func updateTrim(segment: RecordingZoomSegment, edge: TrimEdge, locationX: CGFloat, width: CGFloat) {
        guard let index = model.zoomSegments.firstIndex(where: { $0.id == segment.id }) else { return }
        let time = min(max(0, Double(locationX / width)), 1) * duration
        let updated = RecordingZoomEditor.trimmed(at: index,
                                                  start: edge == .leading ? time : nil,
                                                  end: edge == .trailing ? time : nil,
                                                  in: model.zoomSegments, duration: duration)
        guard let clamped = updated.first(where: { $0.id == segment.id }) else { return }
        dragEdit = DragEdit(id: segment.id, edge: edge, start: clamped.start, end: clamped.end)
    }

    private func commitTrim(segmentID: UUID) {
        guard let edit = dragEdit, edit.id == segmentID else { return }
        dragEdit = nil
        model.trimZoomSegment(id: segmentID, start: edit.start, end: edit.end)
    }

    private func cancelTrim(segmentID: UUID) {
        if dragEdit?.id == segmentID { dragEdit = nil }
    }
}

private struct ZoomTrimHandle: View {
    let width: CGFloat
    let emphasized: Bool
    let enabled: Bool
    let onDrag: (CGFloat) -> Void
    let onEnd: () -> Void
    let onCancel: () -> Void
    @State private var cursorPushed = false
    @GestureState private var gestureActive = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 1)
                .fill(.white.opacity(emphasized ? (enabled ? 0.85 : 0.55) : (enabled ? 0.35 : 0.18)))
                .frame(width: 2, height: 9)
        }
        .frame(width: width, height: 22)
        .contentShape(Rectangle())
        .onHover { setResizeCursor($0) }
        .onDisappear {
            setResizeCursor(false)
            onCancel()
        }
        .onChange(of: gestureActive) { wasActive, nowActive in
            guard wasActive, !nowActive else { return }
            DispatchQueue.main.async { onCancel() }
        }
        .gesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .named("zoomTrack"))
                .updating($gestureActive) { _, state, _ in state = true }
                .onChanged { value in onDrag(value.location.x) }
                .onEnded { _ in onEnd() }
        )
    }

    private func setResizeCursor(_ active: Bool) {
        guard active != cursorPushed else { return }
        cursorPushed = active
        if active { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
    }
}

private struct ZoomSegmentBoundaryPopover: View {
    @ObservedObject var model: RecordingController
    let segmentID: UUID
    let onClose: () -> Void
    @State private var draftStart = 0.0
    @State private var draftEnd = 0.0
    @State private var editingStart = false
    @State private var editingEnd = false

    private var duration: Double { max(0.01, model.seconds) }

    var body: some View {
        if let index = model.zoomSegments.firstIndex(where: { $0.id == segmentID }),
           let bounds = RecordingZoomEditor.allowedBounds(at: index, in: model.zoomSegments, duration: duration) {
            let segment = model.zoomSegments[index]
            let minLength = min(RecordingZoomEditor.minimumDuration, min(segment.end - segment.start, bounds.upperBound - bounds.lowerBound))
            let startLower = bounds.lowerBound
            let startUpper = max(startLower, segment.end - minLength)
            let endLower = min(bounds.upperBound, segment.start + minLength)
            let endUpper = bounds.upperBound
            let shownStart = editingStart ? draftStart : segment.start
            let shownEnd = editingEnd ? draftEnd : segment.end
            let canSetStartToPlayhead = model.position >= startLower - 0.001 && model.position <= startUpper + 0.001
            let canSetEndToPlayhead = model.position >= endLower - 0.001 && model.position <= endUpper + 0.001

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("调整放大起止时间").font(.system(size: 12, weight: .semibold))
                    Spacer()
                    Text(String(format: "%.1fs", max(0, shownEnd - shownStart)))
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(RecordingPalette.accent)
                }

                boundaryRow(
                    title: "开始",
                    value: shownStart,
                    lower: startLower,
                    upper: startUpper,
                    canUsePlayhead: canSetStartToPlayhead,
                    onDraft: { draftStart = $0; editingStart = true },
                    onCommit: {
                        let target = draftStart
                        editingStart = false
                        model.trimZoomSegment(id: segmentID, start: target)
                    },
                    onStep: { delta in
                        model.trimZoomSegment(id: segmentID, start: segment.start + delta)
                    },
                    onUsePlayhead: {
                        model.trimZoomSegment(id: segmentID, start: model.position)
                    }
                )

                boundaryRow(
                    title: "结束",
                    value: shownEnd,
                    lower: endLower,
                    upper: endUpper,
                    canUsePlayhead: canSetEndToPlayhead,
                    onDraft: { draftEnd = $0; editingEnd = true },
                    onCommit: {
                        let target = draftEnd
                        editingEnd = false
                        model.trimZoomSegment(id: segmentID, end: target)
                    },
                    onStep: { delta in
                        model.trimZoomSegment(id: segmentID, end: segment.end + delta)
                    },
                    onUsePlayhead: {
                        model.trimZoomSegment(id: segmentID, end: model.position)
                    }
                )

                Text("可调范围 \(RecordingController.preciseTimeLabel(bounds.lowerBound)) – \(RecordingController.preciseTimeLabel(bounds.upperBound))")
                    .font(.system(size: 10).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .frame(width: 268)
            .preferredColorScheme(.dark)
            .tint(RecordingPalette.accent)
            .onAppear {
                draftStart = segment.start
                draftEnd = segment.end
            }
            .onChange(of: segment) { _, updated in
                if !editingStart { draftStart = updated.start }
                if !editingEnd { draftEnd = updated.end }
            }
        } else {
            Color.clear.frame(width: 1, height: 1).onAppear(perform: onClose)
        }
    }

    private func boundaryRow(
        title: String,
        value: Double,
        lower: Double,
        upper: Double,
        canUsePlayhead: Bool,
        onDraft: @escaping (Double) -> Void,
        onCommit: @escaping () -> Void,
        onStep: @escaping (Double) -> Void,
        onUsePlayhead: @escaping () -> Void
    ) -> some View {
        let adjustable = upper - lower >= 0.05
        let safeUpper = max(lower + 0.05, upper)
        let clampedValue = min(safeUpper, max(lower, value))
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(title).font(.system(size: 11)).foregroundStyle(.secondary)
                Text(RecordingController.preciseTimeLabel(value))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.primary)
                Spacer()
                Button("-0.1") { onStep(-0.1) }
                    .buttonStyle(.bordered).controlSize(.mini)
                    .disabled(value <= lower + 0.001)
                    .accessibilityLabel("\(title)提前 0.1 秒")
                Button("+0.1") { onStep(0.1) }
                    .buttonStyle(.bordered).controlSize(.mini)
                    .disabled(value >= upper - 0.001)
                    .accessibilityLabel("\(title)延后 0.1 秒")
                Button("播放头", action: onUsePlayhead)
                    .buttonStyle(.bordered).controlSize(.mini)
                    .disabled(!canUsePlayhead)
                    .help("将\(title)时间设为当前播放头位置")
            }
            Slider(
                value: Binding(
                    get: { clampedValue },
                    set: { onDraft($0) }
                ),
                in: lower...safeUpper,
                onEditingChanged: { editing in
                    if !editing { onCommit() }
                }
            )
            .controlSize(.small)
            .disabled(!adjustable)
            .accessibilityLabel("\(title)时间")
            .accessibilityValue(RecordingController.preciseTimeLabel(value))
        }
    }
}

private struct RecordingSection<Content: View>: View {
    let title: String
    let symbol: String
    @ViewBuilder var content: Content

    init(_ title: String, symbol: String, @ViewBuilder content: () -> Content) { self.title = title; self.symbol = symbol; self.content = content() }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            Label(title, systemImage: symbol).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.92))
            content.font(.system(size: 12))
        }.toggleStyle(.checkbox)
    }
}

private struct RecordingSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let label: String

    init(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, label: String) { self.title = title; _value = value; self.range = range; self.label = label }

    var body: some View {
        VStack(spacing: 5) {
            HStack { Text(title).foregroundStyle(.secondary); Spacer(); Text(label).monospacedDigit().foregroundStyle(.secondary) }
            Slider(value: $value, in: range).controlSize(.small).accessibilityLabel(title)
        }.font(.system(size: 11))
    }
}

private struct RecordingPlayerView: NSViewRepresentable {
    let player: AVPlayer
    func makeNSView(context: Context) -> AVPlayerView {
        let view = AVPlayerView()
        view.player = player
        view.controlsStyle = .none
        view.videoGravity = .resizeAspect
        return view
    }
    func updateNSView(_ view: AVPlayerView, context: Context) { view.player = player }
}

private struct RecordingCameraView: NSViewRepresentable {
    let session: AVCaptureSession
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.wantsLayer = true
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        view.layer = layer
        return view
    }
    func updateNSView(_ view: NSView, context: Context) { (view.layer as? AVCaptureVideoPreviewLayer)?.session = session }
}

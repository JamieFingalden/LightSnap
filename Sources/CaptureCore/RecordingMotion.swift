import Foundation
import CoreGraphics

public struct RecordingClock {
    public private(set) var origin: Double?
    public private(set) var pausedAt: Double?
    private var pausedDuration = 0.0
    private var validFrom = 0.0

    public init() {}

    public mutating func start(at time: Double) {
        guard origin == nil, time.isFinite else { return }
        origin = time
        validFrom = time
    }

    public mutating func pause(at time: Double) {
        guard origin != nil, pausedAt == nil, time.isFinite else { return }
        pausedAt = max(time, validFrom)
    }

    public mutating func resume(at time: Double) {
        guard let pausedAt, time.isFinite, time >= pausedAt else { return }
        pausedDuration += time - pausedAt
        validFrom = time
        self.pausedAt = nil
    }

    public func time(at time: Double) -> Double? {
        guard let origin, pausedAt == nil, time.isFinite, time >= validFrom else { return nil }
        return max(0, time - origin - pausedDuration)
    }

    public func duration(at time: Double) -> Double {
        guard let origin, time.isFinite else { return 0 }
        return max(0, (pausedAt ?? time) - origin - pausedDuration)
    }
}

public struct RecordingPointer: Codable, Sendable {
    public var time: Double
    public var x: Double
    public var y: Double
    public var visible: Bool
    public var clicked: Bool
    public var cursor: Int

    public init(time: Double, x: Double, y: Double, visible: Bool = true, clicked: Bool = false, cursor: Int = 0) {
        self.time = time
        self.x = x
        self.y = y
        self.visible = visible
        self.clicked = clicked
        self.cursor = cursor
    }

    public var point: CGPoint { CGPoint(x: x, y: y) }
}

public struct RecordingShortcut: Codable, Sendable {
    public let time: Double
    public let label: String
    public init(time: Double, label: String) { self.time = time; self.label = label }
}

public struct RecordingZoomSegment: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var start: Double
    public var end: Double
    public var enabled: Bool

    public init(id: UUID = UUID(), start: Double, end: Double, enabled: Bool = true) {
        self.id = id
        self.start = start
        self.end = end
        self.enabled = enabled
    }
}

public enum RecordingZoomEditor {
    public static let minimumDuration = 0.6
    public static let splitGap = 0.08

    public static func sanitized(_ segments: [RecordingZoomSegment], duration: Double) -> [RecordingZoomSegment] {
        guard duration.isFinite, duration > 0 else { return [] }
        let sorted = segments
            .filter { $0.start.isFinite && $0.end.isFinite }
            .compactMap { segment -> RecordingZoomSegment? in
                let start = min(duration, max(0, segment.start))
                let end = min(duration, max(0, segment.end))
                guard end - start >= 0.05 else { return nil }
                return RecordingZoomSegment(id: segment.id, start: start, end: end, enabled: segment.enabled)
            }
            .sorted { $0.start < $1.start }
        var result: [RecordingZoomSegment] = []
        for var segment in sorted {
            if let previous = result.last, segment.start < previous.end {
                segment.start = previous.end
            }
            if segment.end - segment.start >= 0.05 {
                result.append(segment)
            }
        }
        return result
    }

    public static func segmentIndex(at time: Double, in segments: [RecordingZoomSegment]) -> Int? {
        guard time.isFinite else { return nil }
        return segments.firstIndex { time >= $0.start && time <= $0.end }
    }

    public static func makeSegment(at time: Double, in segments: [RecordingZoomSegment], duration: Double) -> RecordingZoomSegment? {
        guard duration.isFinite, duration > 0, time.isFinite else { return nil }
        let clampedTime = min(duration, max(0, time))
        guard segmentIndex(at: clampedTime, in: segments) == nil else { return nil }
        let prevEnd = segments.last { $0.end <= clampedTime }?.end ?? 0
        let nextStart = segments.first { $0.start >= clampedTime }?.start ?? duration
        let available = nextStart - prevEnd
        let minLength = min(minimumDuration, duration)
        guard available >= minLength - 0.0001 else { return nil }
        let targetLength = min(available, RecordingMotion.defaultLeadIn + RecordingMotion.defaultTailOut)
        var start = clampedTime - RecordingMotion.defaultLeadIn
        var end = start + targetLength
        if start < prevEnd {
            start = prevEnd
            end = min(nextStart, start + targetLength)
        }
        if end > nextStart {
            end = nextStart
            start = max(prevEnd, end - targetLength)
        }
        guard end - start >= minLength - 0.0001 else { return nil }
        return RecordingZoomSegment(start: start, end: end, enabled: true)
    }

    public static func inserting(_ segment: RecordingZoomSegment, into segments: [RecordingZoomSegment]) -> [RecordingZoomSegment] {
        (segments + [segment]).sorted { $0.start < $1.start }
    }

    public static func canSplit(at time: Double, in segments: [RecordingZoomSegment]) -> Bool {
        guard let index = segmentIndex(at: time, in: segments) else { return false }
        let segment = segments[index]
        let halfGap = splitGap / 2
        return (time - halfGap) - segment.start >= minimumDuration && segment.end - (time + halfGap) >= minimumDuration
    }

    public static func split(at time: Double, in segments: [RecordingZoomSegment]) -> [RecordingZoomSegment]? {
        guard canSplit(at: time, in: segments), let index = segmentIndex(at: time, in: segments) else { return nil }
        let segment = segments[index]
        let halfGap = splitGap / 2
        let first = RecordingZoomSegment(id: segment.id, start: segment.start, end: time - halfGap, enabled: segment.enabled)
        let second = RecordingZoomSegment(start: time + halfGap, end: segment.end, enabled: segment.enabled)
        var updated = segments
        updated.replaceSubrange(index...index, with: [first, second])
        return updated
    }

    public static func allowedBounds(at index: Int, in segments: [RecordingZoomSegment], duration: Double) -> ClosedRange<Double>? {
        guard segments.indices.contains(index), duration.isFinite, duration > 0 else { return nil }
        let segment = segments[index]
        let minBound: Double
        let maxBound: Double
        if segment.enabled {
            minBound = segments[..<index].last(where: \.enabled)?.end ?? 0
            maxBound = segments[(index + 1)...].first(where: \.enabled)?.start ?? duration
        } else {
            minBound = index > 0 ? segments[index - 1].end : 0
            maxBound = index + 1 < segments.count ? segments[index + 1].start : duration
        }
        guard maxBound >= minBound else { return nil }
        return minBound...maxBound
    }

    public static func trimmed(at index: Int, start: Double? = nil, end: Double? = nil, in segments: [RecordingZoomSegment], duration: Double) -> [RecordingZoomSegment] {
        guard let bounds = allowedBounds(at: index, in: segments, duration: duration) else { return segments }
        var updated = segments
        var segment = updated[index]
        let minBound = bounds.lowerBound
        let maxBound = bounds.upperBound
        let minLength = min(minimumDuration, min(segment.end - segment.start, maxBound - minBound))
        if let start, start.isFinite {
            segment.start = min(segment.end - minLength, max(minBound, start))
        }
        if let end, end.isFinite {
            segment.end = max(segment.start + minLength, min(maxBound, end))
        }
        updated[index] = segment
        guard segment.enabled else { return updated }
        // 启用段向两侧扩边时，裁让或吸收路径上已跳过的片段，避免被停用段卡住无法拉长。
        var cleaned: [RecordingZoomSegment] = []
        for (itemIndex, var item) in updated.enumerated() {
            if itemIndex == index { cleaned.append(item); continue }
            if !item.enabled {
                if item.end > segment.start && item.start < segment.start {
                    item.end = segment.start
                } else if item.start < segment.end && item.end > segment.end {
                    item.start = segment.end
                } else if item.start >= segment.start && item.end <= segment.end {
                    continue
                }
                if item.end - item.start < 0.05 { continue }
            }
            cleaned.append(item)
        }
        return cleaned
    }

    public static func keepingOnly(id: UUID, in segments: [RecordingZoomSegment]) -> [RecordingZoomSegment] {
        segments.map { RecordingZoomSegment(id: $0.id, start: $0.start, end: $0.end, enabled: $0.id == id) }
    }
}

public struct RecordingMotion: Sendable {
    public static let defaultLeadIn = 0.4
    public static let defaultTailOut = 2.2

    private let pointers: [RecordingPointer]
    private let smoothed: [RecordingPointer]
    private let focus: [RecordingPointer]
    private let lastMoves: [Double]
    private let clicks: [RecordingPointer]
    private let zooms: [ClosedRange<Double>]

    public var clickTimes: [Double] { clicks.map(\.time) }

    public init(pointers: [RecordingPointer], zoomSegments: [RecordingZoomSegment]? = nil) {
        let samples = pointers.filter { $0.time.isFinite && $0.x.isFinite && $0.y.isFinite && $0.time >= 0 }
            .sorted { $0.time < $1.time }
        self.pointers = samples
        smoothed = Self.smooth(samples, response: 0.045)
        focus = Self.smooth(samples, response: 0.22)
        clicks = samples.filter { $0.clicked && $0.visible }
        if let zoomSegments {
            zooms = Self.activeIntervals(from: zoomSegments)
        } else {
            zooms = Self.clickIntervals(from: clicks, duration: nil)
        }
        var moves: [Double] = []
        var lastMove = 0.0
        var previous: RecordingPointer?
        for sample in samples {
            if let previous {
                if hypot(sample.x - previous.x, sample.y - previous.y) > 0.0006 || sample.clicked || sample.visible != previous.visible {
                    lastMove = sample.time
                }
            } else { lastMove = sample.time }
            moves.append(lastMove)
            previous = sample
        }
        lastMoves = moves
    }

    public static func defaultZoomSegments(pointers: [RecordingPointer], duration: Double? = nil) -> [RecordingZoomSegment] {
        let samples = pointers.filter { $0.time.isFinite && $0.x.isFinite && $0.y.isFinite && $0.time >= 0 }
            .sorted { $0.time < $1.time }
        let clicks = samples.filter { $0.clicked && $0.visible }
        let limit = (duration != nil && duration!.isFinite && duration! > 0) ? duration! : Double.infinity
        var intervals: [ClosedRange<Double>] = []
        for click in clicks {
            let start = min(limit, max(0, click.time - defaultLeadIn))
            let end = min(limit, click.time + defaultTailOut)
            guard end > start else { continue }
            if let previous = intervals.last, start < previous.upperBound {
                if start - previous.lowerBound >= RecordingZoomEditor.minimumDuration,
                   end - start >= RecordingZoomEditor.minimumDuration {
                    // 每次独立点击拆成单独片段，方便逐段保留或跳过；相邻两段都启用时渲染阶段仍无缝衔接。
                    intervals[intervals.count - 1] = previous.lowerBound...start
                    intervals.append(start...end)
                } else {
                    // 极短间隔（如双击或片尾残段）合并为同一次动作。
                    intervals[intervals.count - 1] = previous.lowerBound...max(previous.upperBound, end)
                }
            } else { intervals.append(start...end) }
        }
        return intervals.map { RecordingZoomSegment(start: $0.lowerBound, end: $0.upperBound, enabled: true) }
    }

    private static func clickIntervals(from clicks: [RecordingPointer], duration: Double?) -> [ClosedRange<Double>] {
        let limit = (duration != nil && duration!.isFinite && duration! > 0) ? duration! : Double.infinity
        var intervals: [ClosedRange<Double>] = []
        for click in clicks {
            let start = min(limit, max(0, click.time - defaultLeadIn))
            let end = min(limit, click.time + defaultTailOut)
            guard end > start else { continue }
            if let previous = intervals.last, start <= previous.upperBound {
                intervals[intervals.count - 1] = previous.lowerBound...max(previous.upperBound, end)
            } else { intervals.append(start...end) }
        }
        return intervals
    }

    private static func activeIntervals(from segments: [RecordingZoomSegment]) -> [ClosedRange<Double>] {
        let valid = segments
            .filter { $0.enabled && $0.start.isFinite && $0.end.isFinite }
            .compactMap { segment -> ClosedRange<Double>? in
                let start = max(0, segment.start)
                return segment.end > start ? start...segment.end : nil
            }
            .sorted { $0.lowerBound < $1.lowerBound }
        var merged: [ClosedRange<Double>] = []
        for interval in valid {
            if let previous = merged.last, interval.lowerBound <= previous.upperBound {
                merged[merged.count - 1] = previous.lowerBound...max(previous.upperBound, interval.upperBound)
            } else { merged.append(interval) }
        }
        return merged
    }

    public func pointer(at time: Double, smooth: Bool) -> RecordingPointer? {
        interpolate(smooth ? smoothed : pointers, at: time)
    }

    public func opacity(at time: Double, hideIdle: Bool) -> Double {
        guard let index = index(at: time, in: pointers), pointers[index].visible else { return 0 }
        guard hideIdle else { return 1 }
        return 1 - Self.ease((time - lastMoves[index] - 2.0) / 0.35)
    }

    public func zoom(at time: Double, duration: Double, amount: Double) -> Double {
        let index = upperBound(zooms.count) { zooms[$0].lowerBound <= time } - 1
        guard index >= 0, time <= zooms[index].upperBound else { return 1 }
        let interval = zooms[index]
        let end = min(interval.upperBound, duration)
        let span = max(0.001, end - interval.lowerBound)
        let easeIn = min(0.65, span * 0.42)
        let easeOut = min(0.8, span * 0.48)
        let strength = min(Self.ease((time - interval.lowerBound) / easeIn),
                           Self.ease((end - time) / easeOut))
        return 1 + (max(1, amount) - 1) * strength
    }

    public func focalPoint(at time: Double) -> CGPoint {
        guard let value = interpolate(focus, at: time), value.visible else { return CGPoint(x: 0.5, y: 0.5) }
        return value.point
    }

    public func click(at time: Double) -> RecordingPointer? {
        let index = index(at: time, in: clicks)
        guard let index, time - clicks[index].time < 0.45 else { return nil }
        return clicks[index]
    }

    private func interpolate(_ samples: [RecordingPointer], at time: Double) -> RecordingPointer? {
        guard let index = index(at: time, in: samples) else { return nil }
        var value = samples[index]
        if index + 1 < samples.count {
            let next = samples[index + 1]
            // 隐藏、恢复或暂停后跳过插值，避免鼠标从另一块屏幕横穿画面。
            if value.visible == next.visible, next.time - value.time < 0.2 {
                let fraction = max(0, min(1, (time - value.time) / max(0.000001, next.time - value.time)))
                value.x += (next.x - value.x) * fraction
                value.y += (next.y - value.y) * fraction
            }
        }
        return value
    }

    private func index(at time: Double, in samples: [RecordingPointer]) -> Int? {
        let result = upperBound(samples.count) { samples[$0].time <= time } - 1
        return result >= 0 ? result : nil
    }

    private func upperBound(_ count: Int, matching: (Int) -> Bool) -> Int {
        var low = 0
        var high = count
        while low < high {
            let middle = (low + high) / 2
            if matching(middle) { low = middle + 1 } else { high = middle }
        }
        return low
    }

    private static func smooth(_ samples: [RecordingPointer], response: Double) -> [RecordingPointer] {
        guard samples.count > 1 else { return samples }
        var result = samples
        for index in 1..<samples.count {
            let dt = samples[index].time - samples[index - 1].time
            guard dt > 0, dt < 0.2, samples[index].visible == samples[index - 1].visible else { continue }
            let alpha = 1 - exp(-dt / response)
            result[index].x = result[index - 1].x + (samples[index].x - result[index - 1].x) * alpha
            result[index].y = result[index - 1].y + (samples[index].y - result[index - 1].y) * alpha
        }
        // 双向滤波消除单向平滑的跟随延迟，让鼠标仍与点击时刻对齐。
        for index in stride(from: samples.count - 2, through: 0, by: -1) {
            let dt = samples[index + 1].time - samples[index].time
            guard dt > 0, dt < 0.2, samples[index].visible == samples[index + 1].visible else { continue }
            let alpha = 1 - exp(-dt / response)
            result[index].x = result[index + 1].x + (result[index].x - result[index + 1].x) * alpha
            result[index].y = result[index + 1].y + (result[index].y - result[index + 1].y) * alpha
        }
        return result
    }

    public static func ease(_ value: Double) -> Double {
        let t = max(0, min(1, value))
        return t * t * t * (t * (t * 6 - 15) + 10)
    }
}

public enum RecordingGeometry {
    public static func videoSize(aspect: Double, longEdge: Int) -> CGSize {
        let ratio = aspect.isFinite && aspect > 0 ? min(20, max(0.05, aspect)) : 16.0 / 9
        let edge = Double(max(2, min(7680, longEdge)))
        let width = ratio >= 1 ? edge : edge * ratio
        let height = ratio >= 1 ? edge / ratio : edge
        return CGSize(width: max(2, floor(width / 2) * 2), height: max(2, floor(height / 2) * 2))
    }

    public static func viewport(source: CGSize, destination: CGSize, focus: CGPoint, zoom: Double) -> CGRect {
        guard source.width > 0, source.height > 0, destination.width > 0, destination.height > 0 else { return .zero }
        let scale = max(destination.width / source.width, destination.height / source.height) * max(1, zoom)
        let size = CGSize(width: min(source.width, destination.width / scale), height: min(source.height, destination.height / scale))
        let x = min(max(0, focus.x * source.width - size.width / 2), source.width - size.width)
        let y = min(max(0, focus.y * source.height - size.height / 2), source.height - size.height)
        return CGRect(origin: CGPoint(x: x, y: y), size: size)
    }
}

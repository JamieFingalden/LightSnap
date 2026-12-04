import XCTest
import CoreGraphics
import ImageIO
@testable import CaptureCore

final class CaptureCoreTests: XCTestCase {
    private func page(width: Int = 160, height: Int = 1600) -> CGImage {
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let value = UInt8(((y / 3 * 73 + x / 5 * 131) ^ (y / 11 * 43 + x * 7)) % 220 + 20)
                let index = (y * width + x) * 4
                pixels[index] = value
                pixels[index + 1] = UInt8((y * 7 + x * 3) % 256)
                pixels[index + 2] = UInt8(y % 256)
                pixels[index + 3] = 255
            }
        }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: width * 4, space: ImageCodec.colorSpace,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: CGDataProvider(data: Data(pixels) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    }

    private func pixels(_ image: CGImage) throws -> Data {
        let context = try ImageCodec.context(width: image.width, height: image.height)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return Data(bytes: context.data!, count: image.width * image.height * 4)
    }

    func testScrollOffsetAndUnchanged() throws {
        let page = page()
        let first = try GrayFrame(image: page.cropping(to: CGRect(x: 0, y: 0, width: 160, height: 500))!)
        XCTAssertEqual(ScrollMatcher.match(previous: first, current: first), .unchanged)
        for offset in [1, 17, 93, 187, 380] {
            let next = try GrayFrame(image: page.cropping(to: CGRect(x: 0, y: offset, width: 160, height: 500))!)
            XCTAssertEqual(ScrollMatcher.match(previous: first, current: next), .append(offset), "偏移 \(offset) 应精确匹配")
        }
        let reverse = try GrayFrame(image: page.cropping(to: CGRect(x: 0, y: 93, width: 160, height: 500))!)
        XCTAssertEqual(ScrollMatcher.match(previous: reverse, current: first), .uncertain)
    }

    private func stripedPage(period: Int = 20, offset: Int = 0, varied: Bool = false) -> CGImage {
        let width = 160
        let height = 500
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                var value = UInt8(((y + offset) % period) * 12)
                if varied { value = UInt8(((y + offset) % period) * 10 + (x % 7) * 3) }
                let index = (y * width + x) * 4
                pixels[index] = value
                pixels[index + 1] = value
                pixels[index + 2] = value
                pixels[index + 3] = 255
            }
        }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: width * 4, space: ImageCodec.colorSpace,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: CGDataProvider(data: Data(pixels) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    }

    func testEquivalentRivalScanCatchesOffCyclePeriod() throws {
        let width = 160
        let height = 500
        // 周期 20、偏移 7：等价平移为 7、27、47…（≡7 mod 20），全部落在 stride-4 采样格点之外。
        let previous = GrayFrame(pixels: (0..<(width * height)).map { UInt8(($0 / width % 20) * 12) }, width: width, height: height)
        let current = GrayFrame(pixels: (0..<(width * height)).map { UInt8((($0 / width + 7) % 20) * 12) }, width: width, height: height)
        XCTAssertTrue(ScrollMatcher.hasEquivalentRival(previous: previous, current: current, bestShift: 7, bestError: 0, maxShift: 400),
            "逐行扫描必须发现周期对手，否则会在错误平移上拼接")
        let page = page()
        let uniquePrevious = try GrayFrame(image: XCTUnwrap(page.cropping(to: CGRect(x: 0, y: 0, width: 160, height: 500))))
        let uniqueCurrent = try GrayFrame(image: XCTUnwrap(page.cropping(to: CGRect(x: 0, y: 93, width: 160, height: 500))))
        XCTAssertFalse(ScrollMatcher.hasEquivalentRival(previous: uniquePrevious, current: uniqueCurrent, bestShift: 93, bestError: 0, maxShift: 400),
            "非周期内容的唯一对齐不应误报对手")
    }

    func testVisionRefineRejectsRivalOffCyclePeriod() throws {
        let previous = stripedPage(period: 20, offset: 0, varied: true)
        let current = stripedPage(period: 20, offset: 7, varied: true)
        let result = ScrollMatcher.refine(previousImage: previous, currentImage: current,
            previous: try GrayFrame(image: previous), current: try GrayFrame(image: current))
        XCTAssertEqual(result, .uncertain, "周期对手不在采样格点上时，配准复核仍须拒绝拼接")
    }

    func testVisionRefineAgreesWithKnownOffset() throws {
        let page = page()
        let first = try XCTUnwrap(page.cropping(to: CGRect(x: 0, y: 0, width: 160, height: 500)))
        let shifted = try XCTUnwrap(page.cropping(to: CGRect(x: 0, y: 93, width: 160, height: 500)))
        let result = ScrollMatcher.refine(previousImage: first, currentImage: shifted,
            previous: try GrayFrame(image: first), current: try GrayFrame(image: shifted))
        XCTAssertEqual(result, .append(93), "Vision 配准复核应还原已知偏移")
    }

    func testVisionRefineRejectsAmbiguousOverlap() throws {
        let page = page()
        let first = try XCTUnwrap(page.cropping(to: CGRect(x: 0, y: 0, width: 160, height: 500)))
        let unrelated = try XCTUnwrap(page.cropping(to: CGRect(x: 0, y: 900, width: 160, height: 500)))
        XCTAssertEqual(ScrollMatcher.refine(previousImage: first, currentImage: unrelated,
            previous: try GrayFrame(image: first), current: try GrayFrame(image: unrelated)), .uncertain,
            "无重叠的两帧即使经过配准也不得拼接")
        let repetitive = ScrollMatcher.refine(previousImage: stripedPage(), currentImage: stripedPage(offset: 7),
            previous: try GrayFrame(image: stripedPage()), current: try GrayFrame(image: stripedPage(offset: 7)))
        XCTAssertEqual(repetitive, .uncertain, "重复纹理存在多个等价平移时配准复核仍应拒绝")
    }

    func testNoOverlapAndInvalidInputAreRejected() throws {
        let page = page()
        let first = try GrayFrame(image: page.cropping(to: CGRect(x: 0, y: 0, width: 160, height: 500))!)
        let unrelated = try GrayFrame(image: page.cropping(to: CGRect(x: 0, y: 900, width: 160, height: 500))!)
        XCTAssertEqual(ScrollMatcher.match(previous: first, current: unrelated), .uncertain)
        XCTAssertEqual(ScrollMatcher.match(previous: first, current: GrayFrame(pixels: [], width: 160, height: 500)), .uncertain)
    }

    func testRepeatedRowsAreNotSilentlyJoined() {
        let width = 160
        let height = 500
        let previous = GrayFrame(pixels: (0..<(width * height)).map { UInt8((($0 / width) % 20) * 12) }, width: width, height: height)
        let next = GrayFrame(pixels: (0..<(width * height)).map { UInt8(((($0 / width) + 7) % 20) * 12) }, width: width, height: height)
        XCTAssertEqual(ScrollMatcher.match(previous: previous, current: next), .uncertain)
    }

    func testTiledExportPreservesPixelsAndCleansUp() throws {
        let source = page(width: 96, height: 600)
        var document: ImageDocument? = try ImageDocument(width: 96)
        try document!.append(source.cropping(to: CGRect(x: 0, y: 0, width: 96, height: 250))!)
        try document!.append(source.cropping(to: CGRect(x: 0, y: 250, width: 96, height: 350))!)
        let tile = document!.tiles[0].url
        XCTAssertEqual(document!.height, 600)
        let rendered = try document!.render(annotations: [])
        XCTAssertEqual(try pixels(rendered), try pixels(source), "分块合成不得上下颠倒或遗漏像素")
        document = nil
        XCTAssertFalse(FileManager.default.fileExists(atPath: tile.path))
    }

    func testAnnotationHitAndExportPosition() throws {
        let annotation = Annotation(kind: .rectangle, start: CGPoint(x: 20, y: 20), end: CGPoint(x: 80, y: 70),
                                    color: CGColor(colorSpace: ImageCodec.colorSpace, components: [1, 0, 0, 1])!, lineWidth: 4)
        XCTAssertTrue(annotation.contains(CGPoint(x: 20, y: 40), tolerance: 3))
        XCTAssertFalse(annotation.contains(CGPoint(x: 50, y: 45), tolerance: 3))
        let document = try ImageDocument(width: 100)
        try document.append(page(width: 100, height: 200))
        let output = try document.render(annotations: [annotation])
        let data = try pixels(output)
        let index = (40 * 100 + 20) * 4
        XCTAssertEqual(data[index], 255)
        XCTAssertEqual(data[index + 1], 0)
    }

    func testPixelBudgetRejectsOversizedContext() {
        XCTAssertThrowsError(try ImageCodec.context(width: 3000, height: 30000))
        XCTAssertThrowsError(try ImageDocument(width: 0))
    }

    func testPNGEncodingPreservesPixels() throws {
        let image = page(width: 96, height: 180)
        let data = try ImageCodec.pngData(image)
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        let decoded = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertEqual(try pixels(decoded), try pixels(image), "普通复制与贴图复制必须保留原始像素")
    }

    func testSelectiveZoomSegmentsControlZoomIntervals() {
        let samples = (0..<600).map { index in
            RecordingPointer(time: Double(index) / 60, x: 0.25, y: 0.5, clicked: index == 90 || index == 420)
        }
        let defaults = RecordingMotion.defaultZoomSegments(pointers: samples, duration: 10)
        XCTAssertEqual(defaults.count, 2)
        XCTAssertEqual(defaults[0].start, 1.1, accuracy: 0.001)
        XCTAssertEqual(defaults[0].end, 3.7, accuracy: 0.001)
        XCTAssertEqual(defaults[1].start, 6.6, accuracy: 0.001)
        XCTAssertEqual(defaults[1].end, 9.2, accuracy: 0.001)

        let onlySecond = RecordingZoomEditor.keepingOnly(id: defaults[1].id, in: defaults)
        XCTAssertFalse(onlySecond[0].enabled)
        XCTAssertTrue(onlySecond[1].enabled)

        let motion = RecordingMotion(pointers: samples, zoomSegments: onlySecond)
        XCTAssertEqual(motion.zoom(at: 2.2, duration: 10, amount: 1.7), 1.0, accuracy: 0.0001, "未保留的第一段不得放大")
        XCTAssertGreaterThan(motion.zoom(at: 7.8, duration: 10, amount: 1.7), 1.6, "保留的第二段必须正常放大")

        let none = RecordingMotion(pointers: samples, zoomSegments: [])
        XCTAssertEqual(none.zoom(at: 2.2, duration: 10, amount: 1.7), 1.0, accuracy: 0.0001, "空片段列表不得回退到自动全段放大")
        XCTAssertEqual(none.zoom(at: 7.8, duration: 10, amount: 1.7), 1.0, accuracy: 0.0001)

        let fallback = RecordingMotion(pointers: samples, zoomSegments: nil)
        XCTAssertGreaterThan(fallback.zoom(at: 2.2, duration: 10, amount: 1.7), 1.6, "旧记录缺少片段字段时应保持默认点击放大")
        XCTAssertGreaterThan(fallback.zoom(at: 7.8, duration: 10, amount: 1.7), 1.6)
    }

    func testZoomEditorAddSplitTrimAndSanitize() throws {
        let initial = [
            RecordingZoomSegment(start: 1.0, end: 5.0, enabled: true),
            RecordingZoomSegment(start: 8.0, end: 10.0, enabled: true)
        ]

        // 空白处添加
        let added = try XCTUnwrap(RecordingZoomEditor.makeSegment(at: 6.0, in: initial, duration: 12.0))
        XCTAssertGreaterThanOrEqual(added.start, 5.0)
        XCTAssertLessThanOrEqual(added.end, 8.0)
        XCTAssertEqual(added.end - added.start, 2.6, accuracy: 0.001)
        XCTAssertNil(RecordingZoomEditor.makeSegment(at: 3.0, in: initial, duration: 12.0), "已有片段内不可重复添加")

        // 拆分长段
        XCTAssertTrue(RecordingZoomEditor.canSplit(at: 3.0, in: initial))
        XCTAssertFalse(RecordingZoomEditor.canSplit(at: 1.2, in: initial), "离边缘过近不可拆出过短片段")
        let split = try XCTUnwrap(RecordingZoomEditor.split(at: 3.0, in: initial))
        XCTAssertEqual(split.count, 3)
        XCTAssertLessThan(split[0].end, split[1].start)
        XCTAssertEqual(split[0].start, 1.0, accuracy: 0.001)
        XCTAssertEqual(split[1].end, 5.0, accuracy: 0.001)

        // 拖动微调边界不越过邻居或最小长度
        let trimmedRight = RecordingZoomEditor.trimmed(at: 0, end: 9.5, in: initial, duration: 12.0)
        XCTAssertEqual(trimmedRight[0].end, 8.0, accuracy: 0.001, "右边界不得超过下一段起点")
        let trimmedMin = RecordingZoomEditor.trimmed(at: 0, start: 4.9, in: initial, duration: 12.0)
        XCTAssertEqual(trimmedMin[0].end - trimmedMin[0].start, RecordingZoomEditor.minimumDuration, accuracy: 0.001)

        // 异常数据清理与重叠合并
        let messy = [
            RecordingZoomSegment(start: 6.0, end: 14.0, enabled: true),
            RecordingZoomSegment(start: -2.0, end: 3.0, enabled: false),
            RecordingZoomSegment(start: 2.0, end: 7.0, enabled: true),
            RecordingZoomSegment(start: .nan, end: 4.0, enabled: true)
        ]
        let cleaned = RecordingZoomEditor.sanitized(messy, duration: 10.0)
        XCTAssertEqual(cleaned.count, 3)
        XCTAssertEqual(cleaned[0].start, 0.0, accuracy: 0.001)
        XCTAssertEqual(cleaned[0].end, 3.0, accuracy: 0.001)
        XCTAssertEqual(cleaned[1].start, 3.0, accuracy: 0.001)
        XCTAssertEqual(cleaned[1].end, 7.0, accuracy: 0.001)
        XCTAssertEqual(cleaned[2].start, 7.0, accuracy: 0.001)
        XCTAssertEqual(cleaned[2].end, 10.0, accuracy: 0.001)

        // 启用段向右扩边可以推让或吸收紧邻的停用段，但不越过下一个启用段
        let mixed = [
            RecordingZoomSegment(start: 1.0, end: 2.5, enabled: true),
            RecordingZoomSegment(start: 2.5, end: 4.5, enabled: false),
            RecordingZoomSegment(start: 4.5, end: 7.0, enabled: true)
        ]
        let pushed = RecordingZoomEditor.trimmed(at: 0, end: 3.5, in: mixed, duration: 10.0)
        XCTAssertEqual(pushed.count, 3)
        XCTAssertEqual(pushed[0].end, 3.5, accuracy: 0.001)
        XCTAssertEqual(pushed[1].start, 3.5, accuracy: 0.001)
        let absorbed = RecordingZoomEditor.trimmed(at: 0, end: 6.0, in: mixed, duration: 10.0)
        XCTAssertEqual(absorbed.count, 2)
        XCTAssertEqual(absorbed[0].end, 4.5, accuracy: 0.001)

        // 可调边界查询与裁剪规则一致
        let enabledBounds = try XCTUnwrap(RecordingZoomEditor.allowedBounds(at: 0, in: mixed, duration: 10.0))
        XCTAssertEqual(enabledBounds.lowerBound, 0.0, accuracy: 0.001)
        XCTAssertEqual(enabledBounds.upperBound, 4.5, accuracy: 0.001)
        let disabledBounds = try XCTUnwrap(RecordingZoomEditor.allowedBounds(at: 1, in: mixed, duration: 10.0))
        XCTAssertEqual(disabledBounds.lowerBound, 2.5, accuracy: 0.001)
        XCTAssertEqual(disabledBounds.upperBound, 4.5, accuracy: 0.001)
    }

    func testNearbyClicksBecomeSeparateSelectableSegments() {
        // 点击时刻：2.0s、2.25s（双击）、3.5s、5.0s（均在 2.6s 内，但后两次为独立点击）
        let clickIndices: Set<Int> = [120, 135, 210, 300]
        let samples = (0..<600).map { index in
            RecordingPointer(time: Double(index) / 60, x: 0.3, y: 0.4, clicked: clickIndices.contains(index))
        }
        let segments = RecordingMotion.defaultZoomSegments(pointers: samples, duration: 10.0)
        XCTAssertEqual(segments.count, 3, "连续独立点击必须拆成各自可选片段，仅双击合并为同一段")
        XCTAssertEqual(segments[0].start, 1.6, accuracy: 0.01)
        XCTAssertEqual(segments[0].end, 3.1, accuracy: 0.01)
        XCTAssertEqual(segments[1].start, 3.1, accuracy: 0.01)
        XCTAssertEqual(segments[1].end, 4.6, accuracy: 0.01)
        XCTAssertEqual(segments[2].start, 4.6, accuracy: 0.01)
        XCTAssertEqual(segments[2].end, 7.2, accuracy: 0.01)

        // 全选时相邻片段无缝衔接，边界处不会回落到 1.0
        let allEnabled = RecordingMotion(pointers: samples, zoomSegments: segments)
        XCTAssertEqual(allEnabled.zoom(at: 3.1, duration: 10.0, amount: 1.7), 1.7, accuracy: 0.001)

        // 仅保留第一段时，第一段正常达到满倍放大，后续点击完全不放大
        let onlyFirst = RecordingZoomEditor.keepingOnly(id: segments[0].id, in: segments)
        let filtered = RecordingMotion(pointers: samples, zoomSegments: onlyFirst)
        XCTAssertEqual(filtered.zoom(at: 2.3, duration: 10.0, amount: 1.7), 1.7, accuracy: 0.01)
        XCTAssertEqual(filtered.zoom(at: 3.5, duration: 10.0, amount: 1.7), 1.0, accuracy: 0.0001)
        XCTAssertEqual(filtered.zoom(at: 5.2, duration: 10.0, amount: 1.7), 1.0, accuracy: 0.0001)
    }
}

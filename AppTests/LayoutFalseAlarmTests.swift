import AppKit
import Testing

/// RV1-P4: the five false-alarm patterns of the RV1-P3 census, each reproduced on synthetic elements, with the case
/// that must still be found next to it: a control nested in a sibling control, rows off screen in a scroll view, a
/// text field's alignment insets, a text-style font's taller line, and text covered by something drawn above it.
@MainActor
struct LayoutFalseAlarmTests {
    private typealias Fixture = LayoutChecksTests

    // MARK: 1. Nested control

    /// A tab pill (80×24) with its close button (12×11) wholly inside, siblings in the accessibility tree.
    @Test func aControlNestedInAMuchLargerSiblingIsNotAnOverlap() {
        let pill = Fixture.element(1, role: .button, label: "Running, zsh, Close Tab", frame: Self.pill)
        let close = Fixture.element(2, role: .button, label: "", frame: CGRect(x: 66, y: 6.5, width: 12, height: 11))
        #expect(LayoutChecks.overlaps([pill, close]).isEmpty)
        #expect(LayoutChecks.isNested(pill, close))
    }

    @Test func partialOverlapsAndSimilarStacksStillOverlap() {
        let pill = Fixture.element(1, role: .button, label: "Pill", frame: Self.pill)
        let halfOut = Fixture.element(2, role: .button, label: "", frame: CGRect(x: 74, y: 6, width: 12, height: 11))
        // Inside the pill, but more than a quarter of its area (1200 of 1920 pt²).
        let large = Fixture.element(3, role: .button, label: "", frame: CGRect(x: 2, y: 2, width: 60, height: 20))
        let same = Fixture.element(4, role: .button, label: "Twin", frame: Self.pill)
        #expect(LayoutChecks.overlaps([pill, halfOut]).count == 1)
        #expect(Self.pill.contains(large.frame))
        #expect(LayoutChecks.overlaps([pill, large]).count == 1)
        #expect(LayoutChecks.overlaps([pill, same]).count == 1)
    }

    static let pill = CGRect(x: 0, y: 0, width: 80, height: 24)

    /// SwiftUI lists a button's node and the unlabelled AppKit button that draws it as siblings: one control.
    @Test func aSwiftUIButtonAndItsAppKitButtonAreOneControl() {
        let frame = CGRect(x: 641.5, y: 80, width: 38, height: 16.5)
        let node = Fixture.element(1, role: .button, label: "Retry", frame: frame)
        let backing = Fixture.element(2, role: .button, label: "", frame: frame, source: .appKit)
        let labelled = Fixture.element(3, role: .button, label: "Other", frame: frame, source: .appKit)
        let moved = frame.offsetBy(dx: 10, dy: 0)
        let shifted = Fixture.element(4, role: .button, label: "", frame: moved, source: .appKit)
        #expect(LayoutChecks.overlaps([node, backing]).isEmpty)
        #expect(LayoutChecks.overlaps([node, labelled]).count == 1)
        #expect(LayoutChecks.overlaps([node, shifted]).count == 1)
    }

    // MARK: 2. Off-screen rows

    /// A lazy list keeps the rows it has not laid out at one place below its content (`min-list-full-*`: rows 5–11
    /// at y 1135 under a list that shows y 162–409): outside what the scroll view shows, not judged.
    @Test func rowsOutsideTheirScrollViewAreNotJudged() {
        let visible = CGRect(x: 70, y: 162, width: 560, height: 247)
        let shown = Fixture.element(1, role: .button, label: "Row 1", frame: Self.row(y: 170), visibleRect: visible)
        let cut = Fixture.element(2, role: .button, label: "Row 2", frame: Self.row(y: 390), visibleRect: visible)
        let unplaced = (3 ... 6).map {
            Fixture.element($0, role: .button, label: "Row \($0)", frame: Self.row(y: 1135), visibleRect: visible)
        }
        let plain = Fixture.element(9, role: .button, label: "Plain", frame: Self.row(y: 900))
        let kept = LayoutChecks.onScreen([shown, cut, plain] + unplaced)
        #expect(kept.map(\.id) == [1, 2, 9])
        #expect(LayoutChecks.overlaps(LayoutChecks.onScreen(unplaced)).isEmpty)
        #expect(LayoutChecks.overlaps(unplaced).count == 6)
        #expect(LayoutChecks.shownFrame(of: cut).maxY == visible.maxY)
    }

    @Test func rowsStackedOnScreenStillOverlap() {
        let visible = CGRect(x: 0, y: 0, width: 560, height: 400)
        let rows = (1 ... 2).map {
            Fixture.element($0, role: .button, label: "Row \($0)", frame: Self.row(y: 100), visibleRect: visible)
        }
        #expect(LayoutChecks.overlaps(LayoutChecks.onScreen(rows)).count == 1)
    }

    private static func row(y: Double) -> CGRect {
        CGRect(x: 70, y: y, width: 560, height: 40)
    }

    // MARK: 3. Text field insets

    /// `NSTextField` frames reach 2 pt left and right past their `NSViewRepresentable` slot (alignment insets).
    @Test func aTextFieldMayReachItsAlignmentInsetsPastItsParent() {
        let slot = CGRect(x: 112, y: 332, width: 465.5, height: 19)
        let parent = Fixture.element(1, role: .group, label: "", frame: slot)
        let field = Fixture.element(
            2, parent: 1, role: .textField, label: "", frame: slot.insetBy(dx: -2, dy: 0), source: .appKit
        )
        let label = Fixture.element(3, parent: 1, label: "Label", frame: slot.insetBy(dx: -2, dy: 0))
        let farField = Fixture.element(
            4, parent: 1, role: .textField, label: "", frame: slot.insetBy(dx: -3.5, dy: 0), source: .appKit
        )
        let content = CGRect(x: 0, y: 0, width: 800, height: 600)
        let findings = LayoutChecks.outOfBounds([parent, field, label, farField], contentRect: content)
        #expect(findings.map(\.label) == ["Label", ""])
        #expect(findings.last?.measured == 3.5)
        #expect(findings.last?.limit == LayoutAuditLimits.outsideTolerance + LayoutAuditLimits.textFieldOutsetAllowance)
    }

    // MARK: 4. Text-style fonts

    /// A callout label (`Font.callout`: 12 pt in a 17 pt line) whose frame hugs it: before RV1-P4 its height matched
    /// only 13–14 pt system fonts, which measure it ~1.17× too wide.
    @Test func aTextStyleLabelThatFitsItsFrameIsNotTruncated() throws {
        let callout = NSFont.preferredFont(forTextStyle: .callout)
        let label = "Matches: 11 · Files: 4"
        let width = SwiftUITextMetrics.measure(label, font: callout, width: nil).width
        let height = Double(NSLayoutManager().defaultLineHeight(for: callout)) - 0.5
        let fitting = Fixture.element(1, label: label, frame: CGRect(x: 0, y: 0, width: width, height: height))
        let narrow = Fixture.element(
            2, label: label, frame: CGRect(x: 0, y: 30, width: (width * 0.7).rounded(), height: height)
        )
        #expect(LayoutChecks.truncations([fitting]).isEmpty)
        let finding = try #require(LayoutChecks.truncations([narrow]).first)
        #expect(finding.measured == Double(width))
    }

    @Test func textStyleHypothesesComeFirstAndWinTies() throws {
        let callout = NSFont.preferredFont(forTextStyle: .callout)
        let height = Double(NSLayoutManager().defaultLineHeight(for: callout))
        let first = try #require(SwiftUITextMetrics().hypotheses(height: height).first)
        #expect(first.isTextStyle)
        #expect(first.lines == 1)
    }

    // MARK: 5. Covered text

    /// A text below the minimum that something drawn above covers is not judged; the probe is asked only for texts
    /// that fail, and a text it does not cover is still found.
    @Test func coveredTextIsNotJudgedAndOnlyFailingTextIsProbed() {
        let faint = Fixture.element(1, label: "Under the card", frame: CGRect(x: 0, y: 0, width: 120, height: 16))
        let open = Fixture.element(2, label: "Beside the card", frame: CGRect(x: 0, y: 40, width: 120, height: 16))
        let sharp = Fixture.element(3, label: "Sharp", frame: CGRect(x: 0, y: 80, width: 60, height: 16))
        var probed: [Int] = []
        let findings = LayoutChecks.contrast([faint, open, sharp], sample: { rect in
            let text = rect.minY >= 80 ? RGBA(hex: 0x000000) : RGBA(hex: 0xDDDDDD)
            return TextContrastSample(background: RGBA(hex: 0xFFFFFF), text: text, textShare: 0.1)
        }, isCovered: { element in
            probed.append(element.id)
            return element.id == 1
        })
        #expect(findings.map(\.label) == ["Beside the card"])
        #expect(probed == [1, 2])
    }

    /// A Find preview line on its match band: the band fills its rows, so it is never the text's colour; it is the
    /// background only where it is the frame's most common colour (a selected row). Without ink, nothing is judged.
    @Test func aHighlightBandIsNeverTheTextColour() throws {
        let white = NSColor.white
        let band = NSColor(red: 0.88, green: 0.93, blue: 0.98, alpha: 1)
        let block = try Self.drawn(white, bandRows: 0.3 ... 0.7, band: band, ink: .black, inkWidth: 0.3)
        let sample = try #require(block.sample(Self.bandRect))
        #expect(sample.background == RGBA(hex: 0xFFFFFF))
        #expect(sample.text == RGBA(hex: 0x000000))
        let noInk = try Self.drawn(white, bandRows: 0.3 ... 0.7, band: band, ink: white, inkWidth: 0.3)
        #expect(noInk.sample(Self.bandRect) == nil)
        let selected = try Self.drawn(band, bandRows: 0 ... 1, band: band, ink: white, inkWidth: 0.3)
        let row = try #require(selected.sample(Self.bandRect))
        #expect(row.text == RGBA(hex: 0xFFFFFF))
    }

    static let bandRect = CGRect(x: 0, y: 0, width: 100, height: 40)

    /// A light fill dithered across a bin edge (`#DAE8F6` and `#DAE8F8`, two pixels in five the second, so neither is
    /// a band; a tree row's gradient): one colour, so nothing to judge; a real ink beside it is still the text.
    @Test func aBackgroundSplitByTheBinningIsNotTheText() throws {
        let light = (red: 0xDA, green: 0xE8, blue: 0xF6)
        let size = 20
        let bitmap = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ))
        for y in 0 ..< size {
            for x in 0 ..< size {
                var pixel = [light.red, light.green, x % 5 < 2 ? light.blue + 2 : light.blue, 0xFF]
                if y == size / 2, x < size / 2 - 1 {
                    pixel = [0, 0, 0, 0xFF]
                }
                bitmap.setPixel(&pixel, atX: x, y: y)
            }
        }
        let sampler = try #require(TextContrastSampler(bitmap: bitmap, pointWidth: Double(size)))
        let all = CGRect(x: 0, y: 0, width: size, height: size)
        #expect(sampler.sample(all.divided(atDistance: Double(size) / 2 - 1, from: .minYEdge).slice) == nil)
        #expect(sampler.sample(all)?.text == RGBA(hex: 0x000000))
        #expect(ColorHistogram.areNeighbours(0, 0))
        #expect(!ColorHistogram.areNeighbours(0, 2))
    }

    /// A `bandRect` bitmap at scale 2: `background`, `band` across the rows `bandRows` (shares of the height, from the
    /// top), and an `ink` bar `inkWidth` of the width wide over the middle fifth of the band's rows.
    private static func drawn(
        _ background: NSColor, bandRows: ClosedRange<Double>, band: NSColor, ink: NSColor, inkWidth: Double
    ) throws -> TextContrastSampler {
        let scale = 2.0
        let size = CGSize(width: bandRect.width * scale, height: bandRect.height * scale)
        let bitmap = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height), bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0,
            bitsPerPixel: 0
        ))
        let context = try #require(NSGraphicsContext(bitmapImageRep: bitmap))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        background.setFill()
        CGRect(origin: .zero, size: size).fill()
        // AppKit draws bottom-up: a share `s` from the top is `1 - s` from the bottom.
        let bandTop = size.height * (1 - bandRows.lowerBound)
        let bandHeight = size.height * (bandRows.upperBound - bandRows.lowerBound)
        band.setFill()
        CGRect(x: 0, y: bandTop - bandHeight, width: size.width, height: bandHeight).fill()
        ink.setFill()
        CGRect(x: 0, y: bandTop - bandHeight * 0.6, width: size.width * inkWidth, height: bandHeight * 0.2).fill()
        NSGraphicsContext.restoreGraphicsState()
        return try #require(TextContrastSampler(bitmap: bitmap, pointWidth: bandRect.width))
    }

    /// The text's view drawn alone (an opaque black bar over the top half, nothing below) against the window: the
    /// same bar → nothing changed; half the bar redrawn white → half; a grey cover → all. Its transparent half never
    /// counts (anything may show through it).
    @Test func changedShareCountsOpaquePixelsSomethingAboveRedrew() throws {
        let support = LayoutAuditSupportTests.self
        let width = support.pointSize.width
        let own = try #require(TextContrastSampler(
            bitmap: support.bitmap(background: .clear, text: .black, share: 1), pointWidth: width
        ))
        let rect = CGRect(origin: .zero, size: support.pointSize)
        func share(_ background: NSColor, _ text: NSColor, _ textShare: Double) throws -> Double? {
            let window = try #require(TextContrastSampler(
                bitmap: support.bitmap(background: background, text: text, share: textShare), pointWidth: width
            ))
            return window.changedShare(of: own, in: rect)
        }
        #expect(try share(.white, .black, 1) == 0)
        #expect(try share(.white, .black, 0.5) == 0.5)
        #expect(try share(.white, .gray, 1) == 1)
        let nothing = try #require(TextContrastSampler(
            bitmap: support.bitmap(background: .clear, text: .clear, share: 1), pointWidth: width
        ))
        let window = try #require(TextContrastSampler(
            bitmap: support.bitmap(background: .white, text: .black, share: 1), pointWidth: width
        ))
        #expect(window.changedShare(of: nothing, in: rect) == nil)
    }

    // MARK: The exception list

    /// Every entry of the triaged list has a reason of its own, a narrow snapshot pattern, and a real defect says so
    /// (brief RV1-P4 B: no entry keeps the interim reason).
    @Test func everyExceptionHasASpecificReasonAndANarrowPattern() {
        #expect(!LayoutAuditException.all.isEmpty)
        for exception in LayoutAuditException.all {
            #expect(exception.reason.count > LayoutFalseAlarmTests.shortestReason, "\(exception)")
            #expect(!exception.reason.contains("triage pending"), "\(exception)")
            let fixedText = exception.snapshotPattern.replacingOccurrences(of: "*", with: "")
            #expect(fixedText.count >= LayoutFalseAlarmTests.shortestPatternText, "\(exception)")
        }
        let real = LayoutAuditException.all.filter { $0.reason.hasPrefix(LayoutAuditException.realDefectReasonPrefix) }
        #expect(real.allSatisfy { $0.reason.count > LayoutAuditException.realDefectReasonPrefix.count })
    }

    /// Shorter than this, a reason cannot say why (a few words at least).
    static let shortestReason = 40
    /// A snapshot pattern names at least this many characters besides its wildcards (never a bare `*`).
    static let shortestPatternText = 3
}

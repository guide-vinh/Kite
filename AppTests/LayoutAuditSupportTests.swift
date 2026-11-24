import AppKit
import Testing

/// RV1-P1: the audit's support types on synthetic input: the text contrast sampler on a drawn bitmap (backing scale
/// 2, an origin offset), and the exceptions' matching.
@MainActor
struct LayoutAuditSupportTests {
    static let scale = 2
    static let pointSize = CGSize(width: 40, height: 20)

    /// A bitmap `pointSize` at `scale` filled with `background`, with a `text`-coloured bar over the left `share` of
    /// its top half (points: x 0...width × share, y 0...height / 2).
    static func bitmap(background: NSColor, text: NSColor, share: Double) throws -> NSBitmapImageRep {
        let width = Int(pointSize.width) * scale
        let height = Int(pointSize.height) * scale
        let bitmap = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ))
        let context = try #require(NSGraphicsContext(bitmapImageRep: bitmap))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        background.setFill()
        NSRect(x: 0, y: 0, width: width, height: height).fill()
        text.setFill()
        // AppKit draws bottom-up: the top half is the upper rows.
        NSRect(x: 0, y: Double(height) / 2, width: Double(width) * share, height: Double(height) / 2).fill()
        NSGraphicsContext.restoreGraphicsState()
        return bitmap
    }

    @Test func samplerFindsTheBackgroundAndTheTextColour() throws {
        let bitmap = try Self.bitmap(background: .white, text: .black, share: 0.25)
        let sampler = try #require(TextContrastSampler(bitmap: bitmap, pointWidth: Self.pointSize.width))
        #expect(sampler.scale == Double(Self.scale))
        let sample = try #require(sampler.sample(CGRect(origin: .zero, size: Self.pointSize)))
        #expect(sample.background == RGBA(hex: 0xFFFFFF))
        #expect(sample.text == RGBA(hex: 0x000000))
        #expect(abs(sample.textShare - 0.125) < 0.01)
        #expect(abs(sample.ratio - 21) < 0.01)
    }

    @Test func samplerReadsOnlyTheRectAskedForAndHonoursItsOrigin() throws {
        let bitmap = try Self.bitmap(background: .white, text: .black, share: 0.25)
        let sampler = try #require(TextContrastSampler(bitmap: bitmap, pointWidth: Self.pointSize.width))
        // The bottom half holds one colour: nothing to judge.
        #expect(sampler.sample(CGRect(x: 0, y: 10, width: 40, height: 10)) == nil)
        let shifted = try #require(TextContrastSampler(
            bitmap: bitmap, pointWidth: Self.pointSize.width, origin: CGPoint(x: 100, y: 50)
        ))
        #expect(shifted.sample(CGRect(x: 0, y: 0, width: 40, height: 20)) == nil) // Outside the bitmap.
        #expect(shifted.sample(CGRect(x: 100, y: 50, width: 40, height: 20))?.text == RGBA(hex: 0x000000))
    }

    @Test func aColourBelowTheMinimumShareIsNotTheText() throws {
        let tiny = LayoutAuditLimits.contrastMinimumTextShare / 2
        let bitmap = try Self.bitmap(background: .white, text: .black, share: tiny)
        let sampler = try #require(TextContrastSampler(bitmap: bitmap, pointWidth: Self.pointSize.width))
        #expect(sampler.sample(CGRect(origin: .zero, size: Self.pointSize)) == nil)
    }

    // MARK: Exceptions

    static let finding = LayoutFinding(
        kind: .truncated, role: "AXStaticText", label: "Sửa commit cuối", path: "GitCommitView > AXStaticText",
        measured: 212, limit: 180, detail: "needs 212 pt wide, has 180 pt"
    )

    static func exception(
        _ pattern: String,
        kind: LayoutFinding.Kind = .truncated,
        label: String = "commit"
    ) -> LayoutAuditException {
        LayoutAuditException(snapshotPattern: pattern, kind: kind, labelSubstring: label, reason: "test")
    }

    @Test func exceptionsMatchByPatternKindAndLabel() {
        let name = "git-commit-vi-extraLarge-dark"
        #expect(Self.exception("git-commit-*-dark").matches(Self.finding, snapshot: name))
        #expect(Self.exception("*").matches(Self.finding, snapshot: name))
        #expect(Self.exception(name, label: "").matches(Self.finding, snapshot: name))
        #expect(!Self.exception("git-commit-*-light").matches(Self.finding, snapshot: name))
        #expect(!Self.exception("git-commit").matches(Self.finding, snapshot: name))
        #expect(!Self.exception("*", kind: .overlap).matches(Self.finding, snapshot: name))
        #expect(!Self.exception("*", label: "Commit").matches(Self.finding, snapshot: name))
    }

    @Test func findingsDescribeThemselvesOnOneLine() {
        #expect(Self.finding.description
            ==
            "truncated: AXStaticText \"Sửa commit cuối\" (GitCommitView > AXStaticText) needs 212 pt wide, has 180 pt")
    }
}

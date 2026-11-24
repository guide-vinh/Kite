import CoreGraphics
import LiveCheckCore
import Testing

/// LC2 Peer 4: the pure parts of L2.ai.codexPill (mark box, crop, glyph comparison, verdict).
struct L2CodexPillTests {
    /// A sparkle-like star and a code-like `</>`, drawn in `#` on a `.` plate (9 × 9).
    static let sparkle = [
        "....#....",
        "....#....",
        "...###...",
        ".#######.",
        "#########",
        ".#######.",
        "...###...",
        "....#....",
        "....#....",
    ]
    static let code = [
        "......#..",
        "..#...#..",
        ".#...#..#",
        "#....#...",
        "#...#....",
        "#...#....",
        ".#.#....#",
        "..##.....",
        "..#......",
    ]

    /// Ink is an orange like `ClaudeBadge`, the plate a dark grey.
    static func image(_ rows: [String]) throws -> RGBAImage {
        let bytes = rows.flatMap { row in
            row.flatMap { $0 == "#" ? [UInt8(230), 120, 60, 255] : [UInt8(40), 40, 44, 255] }
        }
        let width = rows.first?.count ?? 0
        return try #require(RGBAImage(width: width, height: rows.count, bytesPerRow: width * 4, bytes: bytes))
    }

    static func glyph(_ rows: [String]) throws -> L2PillGlyph {
        try L2PillGlyph(image: image(rows))
    }

    let claudeTexts = ["Claude running, pillclaude"]
    let codexTexts = ["Codex running, pillcodex"]

    @Test func markBoxFollowsThePillAndItsScale() {
        let box = L2PillMarkGeometry.markBox(pill: CGRect(x: 100, y: 50, width: 120, height: 24))
        #expect(box == CGRect(x: 110, y: 54, width: 16, height: 16))
        let large = L2PillMarkGeometry.markBox(pill: CGRect(x: 100, y: 50, width: 150, height: 30))
        #expect(large == CGRect(x: 112.5, y: 55, width: 20, height: 20))
        let pixels = L2PillMarkGeometry.pixelBox(
            box, window: CGRect(x: 80, y: 30, width: 800, height: 600), imageWidth: 1600
        )
        #expect(pixels == CGRect(x: 60, y: 48, width: 32, height: 32))
        #expect(L2PillMarkGeometry.pixelBox(box, window: .zero, imageWidth: 10) == nil)
    }

    @Test func cropKeepsTheBoxAndRefusesOneOutside() throws {
        let image = try Self.image(Self.sparkle)
        let top = try #require(image.cropped(x: 2, y: 0, width: 5, height: 3))
        #expect(top.width == 5 && top.height == 3 && top.bytesPerRow == 20)
        let ink = L2PillGlyph(image: top).ink.map { $0 ? "#" : "." }.joined()
        #expect(ink == "..#.." + "..#.." + ".###.")
        #expect(image.cropped(x: 7, y: 0, width: 3, height: 3) == nil)
        #expect(image.cropped(x: 0, y: 0, width: 0, height: 3) == nil)
    }

    @Test func sameGlyphOverlapsEvenOnePixelOff() throws {
        let sparkle = try Self.glyph(Self.sparkle)
        #expect(sparkle.hasGlyph && sparkle.inkCount == 33)
        #expect(sparkle.overlap(with: sparkle) == 1)
        let shifted = try Self.glyph(Self.sparkle.map { "." + $0.dropLast() })
        #expect(shifted.overlap(with: sparkle) >= Limits.pillSameGlyphOverlap)
        #expect(try Self.glyph(Self.code).overlap(with: sparkle) < Limits.pillSameGlyphOverlap)
        let blank = try Self.glyph(Array(repeating: ".........", count: 9))
        #expect(!blank.hasGlyph && blank.overlap(with: sparkle) < Limits.pillSameGlyphOverlap)
        #expect(sparkle.overlap(with: L2PillGlyph(width: 1, height: 1, ink: [true])) == 0)
    }

    @Test func codexPillWithTheSparkleFails() throws {
        let verdict = try L2CodexPillVerdict.decide(
            claudeTexts: claudeTexts, codexTexts: codexTexts,
            claude: Self.glyph(Self.sparkle), codex: Self.glyph(Self.sparkle)
        )
        #expect(verdict == .claudeSparkle(overlap: 1) && !verdict.passed)
        #expect(verdict.summary.contains("found Claude Code's sparkle (sparkle)"))
        #expect(verdict.summary.contains("expected the Codex mark"))
    }

    @Test func codexPillWithItsOwnGlyphPasses() throws {
        let verdict = try L2CodexPillVerdict.decide(
            claudeTexts: claudeTexts, codexTexts: codexTexts,
            claude: Self.glyph(Self.sparkle), codex: Self.glyph(Self.code)
        )
        #expect(verdict.passed)
        #expect(verdict.summary.hasPrefix("found a glyph of its own"))
    }

    @Test func missingLabelsOrGlyphsAreNeverAPass() throws {
        let sparkle = try Self.glyph(Self.sparkle)
        let code = try Self.glyph(Self.code)
        let unlabelled = L2CodexPillVerdict.decide(
            claudeTexts: claudeTexts, codexTexts: ["Running, pillcodex"], claude: sparkle, codex: code
        )
        #expect(unlabelled == .codexLabelMissing(seen: "Running, pillcodex"))
        let noReference = L2CodexPillVerdict.decide(
            claudeTexts: ["Running"], codexTexts: codexTexts, claude: sparkle, codex: code
        )
        #expect(!noReference.passed && noReference.summary.contains("reference pill"))
        let uncut = L2CodexPillVerdict.decide(
            claudeTexts: claudeTexts, codexTexts: codexTexts, claude: sparkle, codex: nil
        )
        #expect(uncut == .unreadable("a mark box is outside the screenshot"))
        let blank = try Self.glyph(Array(repeating: ".........", count: 9))
        let empty = L2CodexPillVerdict.decide(
            claudeTexts: claudeTexts, codexTexts: codexTexts, claude: sparkle, codex: blank
        )
        #expect(!empty.passed && empty.summary.contains("no glyph drawn"))
    }
}

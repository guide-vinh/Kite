import AppKit
import CoreText
@testable import TerminalKit
import Testing

/// FR-TERM-51 (Kite engine): a one-cell symbol the face lacks draws from a text font, never Apple Color Emoji
/// (`⏺` U+23FA, `✳` U+2733 with the system font, step 50 X4 defect 2); a scalar with default emoji presentation
/// and a scalar followed by VS16 keep the colour emoji font; the cascade's Menlo draws Claude Code's spinner glyphs.
@MainActor
struct TerminalGlyphFallbackTests {
    private nonisolated static let textDefault: [Unicode.Scalar] = ["\u{23FA}", "\u{2733}", "\u{2611}", "\u{26A0}"]
    private nonisolated static let spinner: [Unicode.Scalar] = [
        "\u{2722}", "\u{2733}", "\u{2736}", "\u{273B}", "\u{273D}",
    ]
    private static let size: Double = 13

    private nonisolated static var hasMenlo: Bool {
        NSFont(name: TerminalKitDefaults.monospacedSymbolFontName, size: NSFont.systemFontSize) != nil
    }

    private nonisolated static var hasColorEmoji: Bool {
        let font = CTFontCreateForString(
            NSFont.monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular), "\u{1F600}" as CFString,
            CFRange(location: 0, length: 2)
        )
        return TerminalGlyphFallback.isColorFont(font)
    }

    private static func fontSets() -> [TerminalFontSet] {
        [RenderTestSupport.fonts(), TerminalFontResolver.fontSet(
            name: TerminalKitDefaults.monospacedSymbolFontName, size: size, logger: TerminalTestSupport.logger
        )]
    }

    private static func name(_ font: CTFont) -> String {
        CTFontCopyPostScriptName(font) as String
    }

    @Test(arguments: textDefault)
    func textDefaultSymbolNeverDrawsFromAColourFont(scalar: Unicode.Scalar) throws {
        for fonts in Self.fontSets() {
            let cache = TerminalGlyphCache(fonts: fonts)
            for face in TerminalFontFace.allCases {
                let glyph = try #require(cache.glyph(for: scalar, face: face), "\(face)")
                #expect(!TerminalGlyphFallback.isColorFont(glyph.font), "\(face): \(Self.name(glyph.font))")
            }
        }
    }

    @Test(.enabled(if: hasColorEmoji, "The host has no colour emoji font"))
    func defaultEmojiPresentationKeepsTheEmojiFont() throws {
        let cache = TerminalGlyphCache(fonts: RenderTestSupport.fonts())
        let glyph = try #require(cache.glyph(for: "\u{1F600}", face: .regular))
        #expect(TerminalGlyphFallback.isColorFont(glyph.font), "\(Self.name(glyph.font))")
    }

    @Test(.enabled(if: hasColorEmoji, "The host has no colour emoji font"))
    func vs16ClusterKeepsTheEmojiFont() throws {
        let cache = TerminalGlyphCache(fonts: RenderTestSupport.fonts())
        let line = cache.line(for: "\u{2611}\u{FE0F}", face: .regular)
        let run = try #require((CTLineGetGlyphRuns(line) as? [CTRun])?.first)
        let attributes = try #require(CTRunGetAttributes(run) as? [NSAttributedString.Key: Any])
        let font = try #require(attributes[.font] as? NSFont)
        #expect(TerminalGlyphFallback.isColorFont(font as CTFont), "\(font.fontName)")
    }

    @Test(.enabled(if: hasMenlo, "The host lacks Menlo"), arguments: spinner)
    func spinnerGlyphsComeFromMenloInEveryFaceOfTheSystemFont(scalar: Unicode.Scalar) throws {
        let cache = TerminalGlyphCache(fonts: RenderTestSupport.fonts())
        for face in TerminalFontFace.allCases {
            let glyph = try #require(cache.glyph(for: scalar, face: face), "\(face)")
            #expect(Self.name(glyph.font).hasPrefix("Menlo"), "\(face): \(Self.name(glyph.font))")
        }
    }
}

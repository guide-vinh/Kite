import AppKit
import CoreText
@testable import TerminalKit
import Testing

/// The terminal font carries `TerminalKitDefaults.fallbackFontNames` as a cascade, so Claude Code's `✻` and `⎿`
/// come from a font that has them. Glyph checks skip (with a reason) when the host has none of those fonts.
@MainActor
struct TerminalFontCascadeTests {
    private nonisolated static let size: Double = 13
    private nonisolated static let symbols = ["\u{273B}", "\u{23BF}"]

    private nonisolated static var installedFallbacks: [String] {
        TerminalKitDefaults.fallbackFontNames.filter { NSFont(name: $0, size: CGFloat(size)) != nil }
    }

    private static func cascadeNames(of font: NSFont) -> [String] {
        let list = font.fontDescriptor.object(forKey: .cascadeList) as? [NSFontDescriptor] ?? []
        return list.compactMap { $0.object(forKey: .name) as? String }
    }

    private static func hasGlyph(_ font: CTFont, for text: String) -> Bool {
        let units = Array(text.utf16)
        var glyphs = [CGGlyph](repeating: 0, count: units.count)
        return CTFontGetGlyphsForCharacters(font, units, &glyphs, units.count)
    }

    @Test func resolvedFontCarriesTheInstalledFallbacksInOrder() {
        let font = TerminalFontResolver.font(
            name: TerminalTestSupport.missingFontName, size: Self.size, logger: TerminalTestSupport.logger
        )
        #expect(Self.cascadeNames(of: font) == Self.installedFallbacks)
    }

    @Test func missingFallbackFontsAreSkippedWithoutCrashing() {
        let base = NSFont.monospacedSystemFont(ofSize: CGFloat(Self.size), weight: .regular)
        let none = TerminalFontResolver.withCascade(base, fontNames: [TerminalTestSupport.missingFontName])
        #expect(none == base)
        let some = TerminalFontResolver.withCascade(
            base, fontNames: [TerminalTestSupport.missingFontName] + TerminalKitDefaults.fallbackFontNames
        )
        #expect(Self.cascadeNames(of: some) == Self.installedFallbacks)
    }

    @Test(
        .enabled(if: !installedFallbacks.isEmpty, "The host has none of TerminalKitDefaults.fallbackFontNames"),
        arguments: symbols
    )
    func claudeSymbolsMapToAFontThatHasTheGlyph(symbol: String) {
        let font = TerminalFontResolver.font(
            name: TerminalTestSupport.missingFontName, size: Self.size, logger: TerminalTestSupport.logger
        )
        let range = CFRange(location: 0, length: (symbol as NSString).length)
        let chosen = CTFontCreateForString(font, symbol as CFString, range)
        let name = CTFontCopyPostScriptName(chosen) as String
        #expect(Self.installedFallbacks.contains(name), "\(symbol) → \(name)")
        #expect(Self.hasGlyph(chosen, for: symbol))
    }

    @Test func sessionViewUsesTheCascadingFont() throws {
        let harness = try TerminalInputHarness(mode: .legacy)
        #expect(Self.cascadeNames(of: harness.view.font) == Self.installedFallbacks)
    }

    /// Pins the SwiftTerm limitation documented on `TerminalFontResolver`: bold is derived with `NSFontManager`,
    /// which drops the cascade. If this starts failing, SwiftTerm keeps the cascade and the note can go.
    @Test func boldDerivedByFontManagerDropsTheCascade() {
        let font = TerminalFontResolver.font(
            name: TerminalTestSupport.missingFontName, size: Self.size, logger: TerminalTestSupport.logger
        )
        let bold = NSFontManager.shared.convert(font, toHaveTrait: .boldFontMask)
        #expect(Self.cascadeNames(of: bold).isEmpty)
    }
}

import AppKit
import CoreText
@testable import TerminalKit
import Testing

/// The cascade entry for `⎾ ⎿` (step 43): restricted to those scalars and scaled so their ink reaches the top of
/// SwiftTerm's cell and stays inside its width. Skips (with a reason) when the host lacks the fitted font.
@MainActor
struct TerminalCellFittedFallbackTests {
    nonisolated static let sizes: [Double] = [10, 13, 20]
    /// CoreText reports glyph bounds in fractional points; the scale is computed from the same bounds.
    private static let pointTolerance: CGFloat = 0.01

    private nonisolated static var hasFittedFont: Bool {
        NSFont(name: TerminalKitDefaults.cellFittedFontName, size: NSFont.systemFontSize) != nil
    }

    /// The font CoreText lays `scalar` out in, as SwiftTerm draws it: the font of the first glyph run of a `CTLine`
    /// (`CTFontCreateForString` does not apply the cascade entry's matrix, measured).
    private static func chosenFont(for scalar: Unicode.Scalar, in font: NSFont) throws -> CTFont {
        let text = NSAttributedString(string: String(scalar), attributes: [.font: font])
        let line = CTLineCreateWithAttributedString(text)
        let runs = CTLineGetGlyphRuns(line) as? [CTRun] ?? []
        let run = try #require(runs.first)
        let attributes = CTRunGetAttributes(run) as NSDictionary
        let runFont = try #require(attributes[kCTFontAttributeName])
        return runFont as! CTFont // swiftlint:disable:this force_cast
    }

    @Test(.enabled(if: hasFittedFont, "The host lacks TerminalKitDefaults.cellFittedFontName"), arguments: sizes)
    func cornersReachTheTopOfTheCellInsideItsWidth(size: Double) throws {
        let font = TerminalFontResolver.font(
            name: TerminalTestSupport.missingFontName, size: size, logger: TerminalTestSupport.logger
        )
        for scalar in TerminalKitDefaults.cellFittedScalars.unicodeScalars {
            let chosen = try Self.chosenFont(for: scalar, in: font)
            #expect(CTFontCopyPostScriptName(chosen) as String == TerminalKitDefaults.cellFittedFontName)
            let ink = try #require(TerminalCellFittedFallback.inkBounds(of: scalar, in: chosen))
            let top = TerminalCellFittedFallback.cellTop(of: font)
            #expect(ink.maxY >= top - Self.pointTolerance && ink.maxY <= top + Self.pointTolerance, "\(ink) top \(top)")
            #expect(ink.minY <= 0, "the corner reaches the baseline: \(ink)")
            #expect(ink.maxX <= TerminalCellFittedFallback.cellWidth(of: font) + Self.pointTolerance)
        }
    }

    /// The fitted entry scales nothing but `⎾ ⎿` (`⏵` may still come from the same font through CoreText's own
    /// fallback, unscaled).
    @Test(.enabled(if: hasFittedFont, "The host lacks TerminalKitDefaults.cellFittedFontName"))
    func fittedEntryScalesOnlyItsScalars() throws {
        let font = TerminalFontResolver.font(
            name: TerminalTestSupport.missingFontName, size: TerminalTestSupport.fontSize,
            logger: TerminalTestSupport.logger
        )
        for scalar in ["\u{23BA}", "\u{23F5}", "\u{273B}", "A"] as [Unicode.Scalar] {
            let chosen = try Self.chosenFont(for: scalar, in: font)
            #expect(CTFontGetMatrix(chosen).isIdentity, "U+\(String(scalar.value, radix: 16)) is scaled")
        }
        for scalar in TerminalKitDefaults.cellFittedScalars.unicodeScalars {
            #expect(try !CTFontGetMatrix(Self.chosenFont(for: scalar, in: font)).isIdentity)
        }
    }

    @Test func missingFittedFontGivesAPlainRestrictedEntry() {
        let base = NSFont.monospacedSystemFont(ofSize: CGFloat(TerminalTestSupport.fontSize), weight: .regular)
        let descriptor = TerminalCellFittedFallback.descriptor(
            name: TerminalTestSupport.missingFontName, scalars: TerminalKitDefaults.cellFittedScalars, base: base
        )
        #expect(descriptor.object(forKey: .matrix) == nil)
        #expect(descriptor.object(forKey: .characterSet) != nil)
    }
}

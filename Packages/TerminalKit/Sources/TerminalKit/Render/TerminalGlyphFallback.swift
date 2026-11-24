import CoreText
import Foundation
import TerminalCore

/// Where the glyph cache looks for a scalar its face lacks (TE-REN-02, FR-TERM-16, FR-TERM-51): the face's own
/// cascade in order (`TerminalKitDefaults.fallbackFontNames`, honouring an entry's character set, as SwiftTerm's
/// text layout does), then CoreText's fallback for the string. CoreText prefers Apple Color Emoji for symbols with
/// the Emoji property even when they present as text by default (`⏺` U+23FA, `✳` U+2733); for a one-cell scalar the
/// first font of the face's default cascade without colour glyphs is taken instead, so the symbol draws as text in
/// one cell. A wide scalar (default emoji presentation) keeps the emoji font; a scalar followed by VS16 is a cluster,
/// shaped as a line (`TerminalGlyphCache.line`), and keeps it too.
enum TerminalGlyphFallback {
    static func glyph(for scalar: Unicode.Scalar, in face: CTFont) -> TerminalGlyph? {
        let units = Array(String(scalar).utf16)
        if let glyph = glyph(units, in: face) {
            return glyph
        }
        if let glyph = cascadeGlyph(scalar, units: units, in: face) {
            return glyph
        }
        let text = String(scalar) as CFString
        let fallback = CTFontCreateForString(face, text, CFRange(location: 0, length: units.count))
        if isColorFont(fallback), UnicodeWidth.width(of: scalar) != UnicodeWidth.wide,
           let glyph = textGlyph(units, in: face)
        {
            return glyph
        }
        return glyph(units, in: fallback)
    }

    static func isColorFont(_ font: CTFont) -> Bool {
        CTFontGetSymbolicTraits(font).contains(.traitColorGlyphs)
    }

    /// The glyph from the first entry of `face`'s cascade list that has it, made at the face's size and matrix (a
    /// synthetic italic slants its fallbacks too). An entry restricted to a character set is skipped for others.
    private static func cascadeGlyph(_ scalar: Unicode.Scalar, units: [UniChar], in face: CTFont) -> TerminalGlyph? {
        let descriptor = CTFontCopyFontDescriptor(face)
        let attribute = CTFontDescriptorCopyAttribute(descriptor, kCTFontCascadeListAttribute)
        guard let cascade = attribute as? [CTFontDescriptor] else {
            return nil
        }
        for entry in cascade {
            let characters = CTFontDescriptorCopyAttribute(entry, kCTFontCharacterSetAttribute)
            if let set = characters as? CharacterSet, !set.contains(scalar) {
                continue
            }
            if let glyph = glyph(units, in: font(entry, like: face)) {
                return glyph
            }
        }
        return nil
    }

    /// The glyph from the first font of `face`'s default cascade (CoreText's fallback order) that has no colour
    /// glyphs and draws it; nil when only colour fonts do.
    private static func textGlyph(_ units: [UniChar], in face: CTFont) -> TerminalGlyph? {
        let defaults = CTFontCopyDefaultCascadeListForLanguages(face, nil) as? [CTFontDescriptor] ?? []
        for entry in defaults {
            let candidate = font(entry, like: face)
            if !isColorFont(candidate), let glyph = glyph(units, in: candidate) {
                return glyph
            }
        }
        return nil
    }

    private static func font(_ descriptor: CTFontDescriptor, like face: CTFont) -> CTFont {
        var matrix = CTFontGetMatrix(face)
        if matrix.isIdentity {
            return CTFontCreateWithFontDescriptor(descriptor, CTFontGetSize(face), nil)
        }
        return CTFontCreateWithFontDescriptor(descriptor, CTFontGetSize(face), &matrix)
    }

    private static func glyph(_ units: [UniChar], in font: CTFont) -> TerminalGlyph? {
        var glyphs = [CGGlyph](repeating: 0, count: units.count)
        guard CTFontGetGlyphsForCharacters(font, units, &glyphs, units.count), glyphs[0] != 0 else {
            return nil
        }
        var glyph = glyphs[0]
        let advance = CTFontGetAdvancesForGlyphs(font, .horizontal, &glyph, nil, 1)
        return TerminalGlyph(font: font, glyph: glyph, advance: CGFloat(advance))
    }
}

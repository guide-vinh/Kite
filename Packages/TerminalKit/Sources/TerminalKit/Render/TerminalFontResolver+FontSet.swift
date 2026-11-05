import AppKit
import CoreText
import os

extension TerminalFontResolver {
    /// The regular, bold, italic and bold-italic faces of the font `name` at `size` (TE-REN-02), each with the
    /// `TerminalKitDefaults.fallbackFontNames` cascade. The regular face is exactly `font(name:size:logger:)`.
    /// - A missing italic face is synthesised by skewing the upright face (`syntheticItalicSkew`).
    /// - A missing bold face [design choice] is the regular face: no stroke emboldening, so bold text keeps the
    ///   cell's exact ink and never smears; the look is "not bold" rather than "wrong".
    @MainActor
    static func fontSet(name: String, size: Double, logger: Logger) -> TerminalFontSet {
        let regular = font(name: name, size: size, logger: logger)
        let names = TerminalKitDefaults.fallbackFontNames
        let regularFace = regular as CTFont
        let bold = face(regularFace, traits: .traitBold, fontNames: names) ?? regularFace
        let italic = face(regularFace, traits: .traitItalic, fontNames: names) ?? syntheticItalic(regularFace)
        let boldItalic = face(regularFace, traits: [.traitBold, .traitItalic], fontNames: names)
            ?? syntheticItalic(bold)
        return TerminalFontSet(regular: regularFace, bold: bold, italic: italic, boldItalic: boldItalic)
    }

    /// The face of `font`'s family with `traits`, with the cascade; nil when the family has no such face.
    private static func face(_ font: CTFont, traits: CTFontSymbolicTraits, fontNames: [String]) -> CTFont? {
        guard let styled = CTFontCreateCopyWithSymbolicTraits(font, 0, nil, traits, traits),
              CTFontGetSymbolicTraits(styled).contains(traits)
        else {
            return nil
        }
        return withCascade(styled as NSFont, fontNames: fontNames) as CTFont
    }

    /// `font` slanted by `TerminalRenderLayout.syntheticItalicSkew`, keeping its descriptor (and so its cascade).
    private static func syntheticItalic(_ font: CTFont) -> CTFont {
        var skew = CGAffineTransform(
            a: 1, b: 0, c: TerminalRenderLayout.syntheticItalicSkew, d: 1, tx: 0, ty: 0
        )
        return CTFontCreateWithFontDescriptor(CTFontCopyFontDescriptor(font), CTFontGetSize(font), &skew)
    }
}

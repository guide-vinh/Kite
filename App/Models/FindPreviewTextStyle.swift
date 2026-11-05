import AppKit

/// How the Find in Files preview sets its code: the editor's font (family and size from Settings, as
/// `EditorViewModel.configuration(for:palette:)`) and tab width.
struct FindPreviewTextStyle: Equatable, Sendable {
    /// The font family; `nil` (or a name that is not installed) is the monospaced system font, as in the editor.
    let fontName: String?
    let fontSize: Double
    let tabWidth: Int

    /// The resolved font.
    var font: NSFont {
        let size = CGFloat(fontSize)
        if let fontName, let font = NSFont(name: fontName, size: size) {
            return font
        }
        return .monospacedSystemFont(ofSize: size, weight: .regular)
    }

    /// Height of one preview line: the font's ascent, descent and leading, rounded up to whole points, so the pane
    /// can fit whole lines (`FindPreviewWindow`).
    var lineHeight: CGFloat {
        let font = font
        return (font.ascender - font.descender + font.leading).rounded(.up)
    }

    /// Width of the preview's line-number column for numbers up to `largest` (the font's digit width × digits).
    func gutterWidth(forLargest largest: Int) -> CGFloat {
        let digits = String(max(largest, 1)).count
        let digitWidth = ("0" as NSString).size(withAttributes: [.font: font]).width
        return (digitWidth * CGFloat(digits)).rounded(.up)
    }
}

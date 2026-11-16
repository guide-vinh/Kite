import AppKit

/// The text facts of an AppKit view for the layout audit: its label, whether it is enabled, its font, and — for a
/// label (`NSTextField` that is not editable) or a titled `NSButton` — the size its cell needs to show all of its text.
@MainActor
struct AppKitTextInfo {
    let label: String
    let isEnabled: Bool
    let fontSize: Double?
    let fontWeight: Double?
    let fittingSize: CGSize?

    init(view: NSView) {
        let control = view as? NSControl
        isEnabled = control?.isEnabled ?? true
        fontSize = control?.font.map { Double($0.pointSize) }
        fontWeight = control?.font.flatMap(Self.weight(of:))
        if let field = view as? NSTextField {
            label = field.stringValue
            fittingSize = field.isEditable ? nil : Self.fittingSize(of: field)
        } else if let button = view as? NSButton {
            label = button.title
            fittingSize = button.title.isEmpty ? nil : button.cell?.cellSize
        } else {
            label = view.accessibilityLabel() ?? ""
            fittingSize = nil
        }
    }

    /// A label's needed size: unbounded on one line, or wrapped to its width when it may wrap.
    private static func fittingSize(of field: NSTextField) -> CGSize? {
        guard let cell = field.cell, !field.stringValue.isEmpty else {
            return nil
        }
        let wraps = cell.wraps && !cell.usesSingleLineMode && field.maximumNumberOfLines != 1
        let width = wraps ? field.bounds.width : .greatestFiniteMagnitude
        return cell.cellSize(forBounds: NSRect(x: 0, y: 0, width: width, height: .greatestFiniteMagnitude))
    }

    private static func weight(of font: NSFont) -> Double? {
        let traits = font.fontDescriptor.object(forKey: .traits) as? [NSFontDescriptor.TraitKey: Any]
        return (traits?[.weight] as? NSNumber)?.doubleValue
    }
}

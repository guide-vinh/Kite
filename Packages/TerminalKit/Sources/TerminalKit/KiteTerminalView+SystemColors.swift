import AppKit

/// The colours of a SwiftTerm terminal that has no theme (`TerminalConfiguration.theme == nil`, the default of an
/// embedding host, TEMB): the system's text colour on its text background, resolved for the view's appearance and
/// again whenever that changes, as the Kite engine does (`KiteSystemTerminalColors`). SwiftTerm's own defaults are
/// grey on black in either appearance, and it converts a colour once, so a dynamic system colour would not follow.
/// The cursor is drawn in the text colour, selected text on the system's selected-text background. A theme applied
/// later (`SwiftTermSession.apply(theme:)`) turns this off.
extension KiteTerminalView {
    /// Without a theme the colours follow the new light or dark appearance.
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applySystemColors()
    }

    /// Applies the system colours for the current effective appearance, when `followsSystemColors`.
    func applySystemColors() {
        guard followsSystemColors,
              let foreground = Self.resolved(.textColor, in: effectiveAppearance),
              let background = Self.resolved(.textBackgroundColor, in: effectiveAppearance),
              let selection = Self.resolved(.selectedTextBackgroundColor, in: effectiveAppearance)
        else {
            return // Not following, or a system colour has no sRGB form: the colours set last stay.
        }
        nativeForegroundColor = foreground
        nativeBackgroundColor = background
        caretColor = foreground
        caretTextColor = background
        selectedTextBackgroundColor = selection
        selectedTextForegroundColor = foreground
        getTerminal().updateFullScreen() // Redraw the rows already on screen with the new colours.
        needsDisplay = true
    }

    /// `color` in sRGB as drawn in `appearance`.
    private static func resolved(_ color: NSColor, in appearance: NSAppearance) -> NSColor? {
        var result: NSColor?
        appearance.performAsCurrentDrawingAppearance {
            result = color.usingColorSpace(.sRGB)
        }
        return result
    }
}

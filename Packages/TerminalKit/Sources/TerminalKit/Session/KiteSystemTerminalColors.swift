import AppKit
import CoreKit
import TerminalCore

/// The colours of a Kite terminal that has no theme (`TerminalConfiguration.theme == nil`, T10 fix round A-1): the
/// system's text colour and text background, resolved for an appearance, the cursor in the text colour, the selection
/// in the system's selected-text background (T11), and no ANSI entries
/// (`TerminalRenderColors(foreground:background:cursor:selection:)`). No colour value is invented here.
///
/// If the selection colour cannot be converted to sRGB it falls back to the resolved background, not to a made-up
/// colour: the selection then shows no fill (the selected text is still copied), which is the honest degraded state
/// rather than an invented highlight.
@MainActor
enum KiteSystemTerminalColors {
    static func renderColors(for appearance: NSAppearance) -> TerminalRenderColors {
        var foreground = TerminalDefaults.reportForeground
        var background = TerminalDefaults.reportBackground
        var selection = background
        appearance.performAsCurrentDrawingAppearance {
            foreground = rgb(.textColor, fallback: foreground)
            background = rgb(.textBackgroundColor, fallback: background)
            selection = rgb(.selectedTextBackgroundColor, fallback: background)
        }
        return TerminalRenderColors(
            foreground: foreground, background: background, cursor: foreground, selection: selection
        )
    }

    /// `color` in sRGB under the current drawing appearance; `fallback` (TerminalCore's documented default report
    /// colour, or the resolved background for the selection) only if the system colour cannot be converted.
    private static func rgb(_ color: NSColor, fallback: TerminalRGB) -> TerminalRGB {
        guard let srgb = color.usingColorSpace(.sRGB) else {
            return fallback
        }
        return TerminalRenderColors.rgb(CoreKit.TerminalColor(
            red: Double(srgb.redComponent), green: Double(srgb.greenComponent), blue: Double(srgb.blueComponent)
        ))
    }
}

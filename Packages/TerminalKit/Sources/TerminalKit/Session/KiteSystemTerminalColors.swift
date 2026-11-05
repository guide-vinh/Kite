import AppKit
import CoreKit
import TerminalCore

/// The colours of a Kite terminal that has no theme (`TerminalConfiguration.theme == nil`, T10 fix round A-1): the
/// system's text colour and text background, resolved for an appearance, the cursor in the text colour, and no ANSI
/// entries (`TerminalRenderColors(foreground:background:cursor:)`). No colour value is invented here.
///
/// The selection colour of the fix round (`NSColor.selectedTextBackgroundColor`) has no place yet: the renderer
/// draws no selection until T11.
@MainActor
enum KiteSystemTerminalColors {
    static func renderColors(for appearance: NSAppearance) -> TerminalRenderColors {
        var foreground = TerminalDefaults.reportForeground
        var background = TerminalDefaults.reportBackground
        appearance.performAsCurrentDrawingAppearance {
            foreground = rgb(.textColor, fallback: foreground)
            background = rgb(.textBackgroundColor, fallback: background)
        }
        return TerminalRenderColors(foreground: foreground, background: background, cursor: foreground)
    }

    /// `color` in sRGB under the current drawing appearance; `fallback` (TerminalCore's documented default report
    /// colour) only if the system colour cannot be converted.
    private static func rgb(_ color: NSColor, fallback: TerminalRGB) -> TerminalRGB {
        guard let srgb = color.usingColorSpace(.sRGB) else {
            return fallback
        }
        return TerminalRenderColors.rgb(CoreKit.TerminalColor(
            red: Double(srgb.redComponent), green: Double(srgb.greenComponent), blue: Double(srgb.blueComponent)
        ))
    }
}

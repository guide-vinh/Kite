import AppKit
import CoreKit
import TerminalCore

extension TerminalGridView {
    /// New theme colours: every row is repainted.
    func apply(theme: TerminalTheme) {
        apply(colors: TerminalRenderColors(theme: theme))
    }

    /// New colours (a theme, or the system colours when there is none): every row is repainted.
    func apply(colors: TerminalRenderColors) {
        renderer.apply(colors: colors)
        invalidate([bounds])
    }
}

import AppKit
import CoreKit
import SwiftTerm

/// Theme and font of a `SwiftTermSession`.
public extension SwiftTermSession {
    func apply(theme: TerminalTheme) {
        terminalView.followsSystemColors = false
        Self.install(theme, on: terminalView)
    }

    /// Replaces the view's font (with the symbol cascade of `TerminalFontResolver`); SwiftTerm re-measures its cells
    /// and redraws. The new grid reaches the pty at once: a zoom step is one change, not a frame of an animation.
    func apply(fontName: String, size: Double) {
        delegateProxy.resizingAtOnce {
            terminalView.font = TerminalFontResolver.font(name: fontName, size: size, logger: logger)
        }
    }

    /// The cursor's shape and blink from Settings; a program's DECSCUSR style stays until it resets (`+Cursor`).
    func apply(cursor: TerminalCursorSetting) {
        terminalView.apply(cursor: cursor)
    }
}

extension SwiftTermSession {
    /// Default colors first: SwiftTerm derives the extended palette from them when the 16 ANSI colors are installed.
    /// Selected text and the text under the block cursor keep a readable color (SwiftTerm's defaults are fixed
    /// black, and the foreground on the cursor fill).
    static func install(_ theme: TerminalTheme, on view: LocalProcessTerminalView) {
        view.nativeForegroundColor = TerminalThemeMapping.nsColor(theme.foreground)
        view.nativeBackgroundColor = TerminalThemeMapping.nsColor(theme.background)
        view.installColors(TerminalThemeMapping.swiftTermPalette(theme.ansi))
        view.caretColor = TerminalThemeMapping.nsColor(theme.cursor)
        view.caretTextColor = TerminalThemeMapping.nsColor(theme.background)
        view.selectedTextBackgroundColor = TerminalThemeMapping.nsColor(theme.selection)
        view.selectedTextForegroundColor = TerminalThemeMapping.nsColor(theme.foreground)
        view.getTerminal().updateFullScreen() // Redraw the rows already on screen with the new colors.
        view.needsDisplay = true
    }
}

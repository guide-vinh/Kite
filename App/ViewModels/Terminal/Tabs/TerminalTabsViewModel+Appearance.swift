import CoreKit
import Foundation

/// The terminal palette and the surface around it, applied to every session of the panel (`TerminalAppearanceSync`).
extension TerminalTabsViewModel {
    /// The theme of the terminal palette and of the surface around it (observable through the settings model).
    var terminalThemeID: ThemeID {
        appearanceSync.terminalThemeID
    }

    /// The colors for the current appearance, set by the panel; new sessions start with them.
    var theme: TerminalTheme? {
        appearanceSync.theme
    }

    /// Sets the terminal colors (on first appearance and whenever light/dark changes) for every open session and the
    /// sessions opened later.
    func apply(theme: TerminalTheme) {
        appearanceSync.apply(theme: theme)
    }

    /// The panel's light/dark appearance (on first appearance and on every change): applies the terminal theme's
    /// palette for it.
    func applyAppearance(isDark: Bool) {
        appearanceSync.applyAppearance(isDark: isDark)
    }
}

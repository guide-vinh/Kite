import AppKit
import CoreKit
import Foundation
import Observation

/// Keeps the terminal sessions of one panel in step with the shared `AppearanceSettingsViewModel`: the panel's
/// light/dark appearance and the terminal theme pick the colors, the settings pick the font and cursor. Changes are
/// applied to every open session (from `sessions`) without recreating any view; new sessions start with `theme`.
@MainActor
final class TerminalAppearanceSync {
    /// The sessions to update; set by the owner once it is initialized.
    var sessions: @MainActor () -> [any TerminalSession] = { [] }
    /// The colors for the current appearance, set by the panel; new sessions start with them.
    private(set) var theme: TerminalTheme?

    private let appearance: AppearanceSettingsViewModel
    /// Whether the panel is drawn dark; `nil` until the panel reports its appearance.
    private var isDark: Bool?
    /// The font the open sessions use (set at init from the settings, then on every change).
    private var fontName: String
    private var fontSize: Double
    /// The cursor the open sessions use (set at init from the settings, then on every change).
    private var cursor: TerminalCursorSetting
    private var isStopped = false

    init(appearance: AppearanceSettingsViewModel) {
        self.appearance = appearance
        fontName = appearance.resolvedTerminalFontName
        fontSize = appearance.terminalFontSize
        cursor = appearance.terminalCursor
    }

    /// The theme of the terminal palette and of the surface around it (observable through the settings model).
    var terminalThemeID: ThemeID {
        appearance.effectiveTerminalTheme
    }

    /// Sets the terminal colors for every open session and the sessions opened later.
    func apply(theme: TerminalTheme) {
        guard theme != self.theme else {
            return
        }
        self.theme = theme
        for session in sessions() {
            session.apply(theme: theme)
        }
    }

    /// The panel's light/dark appearance: applies the terminal theme's palette for it.
    func applyAppearance(isDark: Bool) {
        self.isDark = isDark
        applyTerminalTheme()
    }

    /// Starts following the settings; stops after `stop()` (or once this object is gone).
    func startObserving() {
        observeAppearanceSettings()
    }

    func stop() {
        isStopped = true
    }

    // MARK: Private

    /// Applies the effective terminal theme for the panel's appearance; nothing before the panel reported it.
    private func applyTerminalTheme() {
        guard let isDark else {
            return
        }
        let name: NSAppearance.Name = isDark ? .darkAqua : .aqua
        guard let nsAppearance = NSAppearance(named: name) else {
            return // Aqua and Dark Aqua always exist; nothing to apply otherwise.
        }
        apply(theme: KiteTheme.terminalTheme(for: appearance.effectiveTerminalTheme, appearance: nsAppearance))
    }

    /// Applies the settings' terminal font to every open session when it changed.
    private func applyTerminalFont() {
        let name = appearance.resolvedTerminalFontName
        let size = appearance.terminalFontSize
        guard name != fontName || size != fontSize else {
            return
        }
        fontName = name
        fontSize = size
        for session in sessions() {
            session.apply(fontName: name, size: size)
        }
    }

    /// Applies the settings' cursor to every open session when it changed.
    private func applyTerminalCursor() {
        let newCursor = appearance.terminalCursor
        guard newCursor != cursor else {
            return
        }
        cursor = newCursor
        for session in sessions() {
            session.apply(cursor: newCursor)
        }
    }

    /// Re-applies the terminal theme, font and cursor after every change of the values they come from. Observation
    /// fires before the change is stored, so the work runs in a main-actor task that reads the new values, then
    /// observes again. Stops once stopped (or this object is gone).
    private func observeAppearanceSettings() {
        withObservationTracking {
            _ = appearance.effectiveTerminalTheme
            _ = appearance.resolvedTerminalFontName
            _ = appearance.terminalFontSize
            _ = appearance.terminalCursor
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, !isStopped else {
                    return
                }
                applyTerminalTheme()
                applyTerminalFont()
                applyTerminalCursor()
                observeAppearanceSettings()
            }
        }
    }
}

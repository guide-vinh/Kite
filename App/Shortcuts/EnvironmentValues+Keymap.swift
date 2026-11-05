import SwiftUI

extension EnvironmentValues {
    /// The current keymap. Window roots set it from the shared `KeymapSettingsViewModel` (`keymap(_:)`), so views
    /// re-render when the preset changes; the default is the default preset's, for views hosted without a window
    /// root (previews, tests).
    @Entry var keymap = ShortcutRegistry.keymap(for: AppSettings.keymapPreset.defaultValue)
}

extension View {
    /// Puts `settings`' current keymap in the environment (observed: a new preset re-renders the dependent views).
    func keymap(_ settings: KeymapSettingsViewModel) -> some View {
        modifier(KeymapEnvironmentModifier(settings: settings))
    }

    /// The key equivalent of `shortcut`; none when the action is unbound in the current preset.
    func keyboardShortcut(_ shortcut: Shortcut?) -> some View {
        keyboardShortcut(shortcut?.keyboardShortcut)
    }
}

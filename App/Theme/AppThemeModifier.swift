import SwiftUI

/// Applies the app theme to a window's content: its `Palette` in the environment and its accent as the tint (focus
/// rings, prominent buttons and other tinted controls). Observes the shared settings model, so changing the theme
/// re-renders the dependent views of every window in place (no view identity changes: terminal views stay).
struct AppThemeModifier: ViewModifier {
    let settings: AppearanceSettingsViewModel

    func body(content: Content) -> some View {
        let palette = Palette(theme: settings.appTheme)
        content
            .environment(\.palette, palette)
            .tint(palette.accent)
    }
}

extension View {
    /// Draws this window content in the app theme chosen in `settings` (see `AppThemeModifier`).
    func appTheme(_ settings: AppearanceSettingsViewModel) -> some View {
        modifier(AppThemeModifier(settings: settings))
    }
}

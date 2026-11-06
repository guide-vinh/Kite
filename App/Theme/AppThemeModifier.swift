import SwiftUI

/// Applies the app theme to a window's content: its `Palette` in the environment and its accent as the tint (focus
/// rings, prominent buttons and other tinted controls), plus the UI text size's scale (`\.uiScale`), the sidebar text
/// size's `SidebarTypography` (scaled by it), the app's
/// Transparency and Show path bar settings and the live system Reduce Transparency setting
/// (`ReduceTransparencyModifier`). Observes the
/// shared settings model, so changing the theme or a text size re-renders the dependent views of every
/// window in place (no view identity changes: terminal views stay).
struct AppThemeModifier: ViewModifier {
    let settings: AppearanceSettingsViewModel

    func body(content: Content) -> some View {
        let palette = Palette(theme: settings.appTheme)
        let scale = settings.uiTextSize.scale
        content
            .environment(\.palette, palette)
            .environment(\.uiScale, scale)
            .environment(\.sidebarTypography, SidebarTypography.tokens(for: settings.sidebarTextSize, scale: scale))
            .tint(palette.accent)
            .environment(\.usesTransparency, settings.usesTransparency)
            .environment(\.showsPathBar, settings.showsPathBar)
            .modifier(ReduceTransparencyModifier())
    }
}

extension View {
    /// Draws this window content in the app theme chosen in `settings` (see `AppThemeModifier`).
    func appTheme(_ settings: AppearanceSettingsViewModel) -> some View {
        modifier(AppThemeModifier(settings: settings))
    }
}

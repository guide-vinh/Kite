import SwiftUI

extension EnvironmentValues {
    /// Whether the editor shows the path bar (breadcrumb) under its tab band (Settings > Appearance > Show path bar,
    /// `AppSettings.showsPathBar`); window roots set it from the appearance settings (`AppThemeModifier`).
    @Entry var showsPathBar = true
}

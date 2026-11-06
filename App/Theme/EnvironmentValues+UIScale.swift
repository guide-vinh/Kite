import SwiftUI

extension EnvironmentValues {
    /// The UI text size's scale (Settings > Appearance > Text size). Window roots set it from the shared settings
    /// (`appTheme(_:)`); the default is Medium, so a view hosted without a window root (previews, tests) draws today's
    /// sizes.
    @Entry var uiScale = AppSettings.uiTextSize.defaultValue.scale
}

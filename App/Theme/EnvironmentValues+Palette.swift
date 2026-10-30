import SwiftUI

extension EnvironmentValues {
    /// The palette of the window's app theme. Window roots set it from the app theme setting (`appTheme(_:)`); the
    /// default is the default theme's, so a view hosted without a window root (previews, tests) draws that theme.
    @Entry var palette = Palette(theme: AppSettings.appTheme.defaultValue)
}

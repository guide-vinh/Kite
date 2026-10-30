import SwiftUI

extension EnvironmentValues {
    /// The sidebar list and tab label typography for the chosen sidebar text size. Window roots set it from the
    /// shared settings (`appTheme(_:)`); the default is Medium, so a view hosted without a window root (previews,
    /// tests) draws the original sizes.
    @Entry var sidebarTypography = SidebarTypography.tokens(for: AppSettings.sidebarTextSize.defaultValue)
}

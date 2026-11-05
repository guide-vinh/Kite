import SwiftUI

extension EnvironmentValues {
    /// Whether the system's Reduce Transparency setting is on: the shell (`ShellGlassBackground`) then draws its flat
    /// theme colour instead of the vibrant material. Window roots set it live (`ReduceTransparencyModifier`); the
    /// default `false` keeps hosted views (previews, tests) on the material.
    @Entry var reducesTransparency = false
    /// The app's own Transparency setting (Settings > Appearance, `AppSettings.usesTransparency`); window roots set it
    /// from the appearance settings (`AppThemeModifier`). Off: the shell is flat.
    @Entry var usesTransparency = true
}

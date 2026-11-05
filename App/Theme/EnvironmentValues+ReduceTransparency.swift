import SwiftUI

extension EnvironmentValues {
    /// Whether the system's Reduce Transparency setting is on: glass surfaces (`SidebarBackground`) then draw their
    /// flat theme colour instead of the vibrant material. Window roots set it live (`ReduceTransparencyModifier`); the
    /// default `false` keeps hosted views (previews, tests) on the material.
    @Entry var reducesTransparency = false
}

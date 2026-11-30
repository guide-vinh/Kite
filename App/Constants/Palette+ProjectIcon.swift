import AppKit
import SwiftUI

/// The project icon's plate (ADR 2026-11-30 project-rail-shows-the-project-icon).
extension Palette {
    /// Under a project's own icon, seen where the icon is transparent: white in both appearances and every theme
    /// (`alternateSelectedControlTextColor`, as `onSelection`). A favicon or logo is drawn for a light page, so a dark
    /// mark stays legible on the dark glass; a theme surface (`cardBackground`) hid it in dark mode.
    var projectIconPlate: Color {
        Color(nsColor: .alternateSelectedControlTextColor)
    }
}

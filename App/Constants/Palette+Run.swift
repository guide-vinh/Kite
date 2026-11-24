import AppKit
import SwiftUI

/// The Run segment's semantic colours (step 47): system colours, so they follow light and dark mode and the
/// accessibility settings.
extension Palette {
    /// Warning icons of the Problems list (errors use `systemRed`).
    var systemOrange: Color {
        Color(nsColor: .systemOrange)
    }
}

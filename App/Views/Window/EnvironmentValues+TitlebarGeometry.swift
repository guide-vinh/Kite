import SwiftUI

extension EnvironmentValues {
    /// The window's traffic-light row (set by `WindowChromeModifier`).
    @Entry var titlebarGeometry = TitlebarGeometry.measuredDefault
}

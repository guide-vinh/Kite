import CoreKit
import SwiftUI

extension Color {
    /// A terminal palette colour (sRGB components resolved from the theme's asset colours by `KiteTheme`).
    init(terminalColor: TerminalColor) {
        self.init(
            .sRGB,
            red: terminalColor.red,
            green: terminalColor.green,
            blue: terminalColor.blue,
            opacity: terminalColor.alpha
        )
    }
}

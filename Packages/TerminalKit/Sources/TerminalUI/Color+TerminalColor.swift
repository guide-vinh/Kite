import CoreKit
import SwiftUI

/// SwiftUI colors from the CoreKit terminal palette.
public extension Color {
    /// A terminal palette colour (sRGB components resolved by the host from its theme).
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

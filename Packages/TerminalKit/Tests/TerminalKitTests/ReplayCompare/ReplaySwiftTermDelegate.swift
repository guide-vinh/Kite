import SwiftTerm
import TerminalCore

/// The delegate of SwiftTerm's headless `Terminal` in the replay comparison (brief T16 B2): collects every reply in
/// order, tracks cursor visibility (SwiftTerm reports it only through `showCursor`/`hideCursor`), and answers colour
/// queries with the same fixed colours as `ScreenReplayRunner.configuration`. Every other callback keeps SwiftTerm's
/// default. Public API only.
final class ReplaySwiftTermDelegate: SwiftTerm.TerminalDelegate {
    private(set) var replies: [UInt8] = []
    private(set) var cursorVisible = true

    func send(source _: SwiftTerm.Terminal, data: ArraySlice<UInt8>) {
        replies += data
    }

    func showCursor(source _: SwiftTerm.Terminal) {
        cursorVisible = true
    }

    func hideCursor(source _: SwiftTerm.Terminal) {
        cursorVisible = false
    }

    func getColors(source _: SwiftTerm.Terminal) -> (foreground: SwiftTerm.Color, background: SwiftTerm.Color) {
        let colors = ScreenReplayRunner.configuration.reportColors
        return (Self.color(colors.foreground), Self.color(colors.background))
    }

    private static func color(_ rgb: TerminalRGB) -> SwiftTerm.Color {
        SwiftTerm.Color(red8: UInt16(rgb.red), green8: UInt16(rgb.green), blue8: UInt16(rgb.blue))
    }
}

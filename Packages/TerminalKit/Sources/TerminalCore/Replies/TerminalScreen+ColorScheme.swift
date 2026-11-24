import Foundation

/// Colour-scheme reports (Contour's dark/light mode protocol, also implemented by Ghostty and kitty;
/// `contour-terminal.org/vt-extensions/color-palette-update-notifications`): `CSI ? 996 n` is answered with
/// `CSI ? 997 ; 1 n` (dark) or `CSI ? 997 ; 2 n` (light). With DEC private mode 2031 set, the same report is sent
/// unprompted when a configuration update flips the scheme. Setting the mode and a configuration update with the same
/// scheme send nothing, so unprompted reports come only from real flips, which the host makes. The reply holds only
/// fixed bytes (`ReplyByte`), never bytes a program sent.
extension TerminalScreen {
    /// The scheme of the configured report colours (`TerminalColorScheme(background:)`).
    var colorScheme: TerminalColorScheme {
        host.configuration.reportColors.colorScheme
    }

    /// Queues `CSI ? 997 ; Ps n` for the current scheme.
    mutating func reportColorScheme() {
        let value = switch colorScheme {
        case .dark: ReplyByte.colorSchemeDark
        case .light: ReplyByte.colorSchemeLight
        }
        sendReply(TerminalReply.csi(
            marker: ReplyByte.decPrivateMarker,
            [ReplyByte.colorSchemeReport, value],
            final: ReplyByte.statusFinal
        ))
    }

    /// After a configuration update: reports the scheme when mode 2031 is set and it differs from `previous`.
    mutating func reportColorSchemeChange(from previous: TerminalColorScheme) {
        guard modes.colorSchemeReporting, colorScheme != previous else {
            return
        }
        reportColorScheme()
    }
}

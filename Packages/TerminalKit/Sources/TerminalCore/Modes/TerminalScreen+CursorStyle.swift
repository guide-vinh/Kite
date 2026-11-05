import Foundation

/// DECSCUSR (`CSI Ps SP q`, TE-SEQ-21) and the host's configuration.
public extension TerminalScreen {
    /// The host's configuration (identity, report colours, clipboard policy, local hosts, default cursor style).
    var configuration: TerminalEmulatorConfiguration {
        host.configuration
    }

    /// Replaces the configuration. When the cursor still has the old default style, it takes the new default (a
    /// program that never sent DECSCUSR follows the setting); a style a program chose is kept.
    mutating func updateConfiguration(_ configuration: TerminalEmulatorConfiguration) {
        if cursorStyle == host.configuration.defaultCursorStyle {
            cursorStyle = configuration.defaultCursorStyle
        }
        host.configuration = configuration
    }

    /// DECSCUSR: 0 → the configured default, 1–6 → that style; any other number is ignored.
    internal mutating func setCursorStyle(_ number: Int) -> SequenceOutcome {
        if number == 0 {
            cursorStyle = host.configuration.defaultCursorStyle
            return .handled
        }
        guard let style = ScreenCursorStyle(decscusr: number) else {
            return .ignored
        }
        cursorStyle = style
        return .handled
    }
}

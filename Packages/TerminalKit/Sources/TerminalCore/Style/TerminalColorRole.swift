import Foundation

/// What a colour is used for; decides what `TerminalColor.default` resolves to.
public enum TerminalColorRole: Sendable {
    case foreground
    case background
    /// The underline colour (SGR 58); its default is the default foreground.
    case underline
}

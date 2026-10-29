/// The 16 ANSI colors of a terminal theme, named so a palette can never have the wrong count or order.
public struct TerminalANSIPalette: Sendable, Equatable {
    public let black: TerminalColor
    public let red: TerminalColor
    public let green: TerminalColor
    public let yellow: TerminalColor
    public let blue: TerminalColor
    public let magenta: TerminalColor
    public let cyan: TerminalColor
    public let white: TerminalColor
    public let brightBlack: TerminalColor
    public let brightRed: TerminalColor
    public let brightGreen: TerminalColor
    public let brightYellow: TerminalColor
    public let brightBlue: TerminalColor
    public let brightMagenta: TerminalColor
    public let brightCyan: TerminalColor
    public let brightWhite: TerminalColor

    public init(
        black: TerminalColor, red: TerminalColor, green: TerminalColor, yellow: TerminalColor,
        blue: TerminalColor, magenta: TerminalColor, cyan: TerminalColor, white: TerminalColor,
        brightBlack: TerminalColor, brightRed: TerminalColor, brightGreen: TerminalColor,
        brightYellow: TerminalColor, brightBlue: TerminalColor, brightMagenta: TerminalColor,
        brightCyan: TerminalColor, brightWhite: TerminalColor
    ) {
        self.black = black
        self.red = red
        self.green = green
        self.yellow = yellow
        self.blue = blue
        self.magenta = magenta
        self.cyan = cyan
        self.white = white
        self.brightBlack = brightBlack
        self.brightRed = brightRed
        self.brightGreen = brightGreen
        self.brightYellow = brightYellow
        self.brightBlue = brightBlue
        self.brightMagenta = brightMagenta
        self.brightCyan = brightCyan
        self.brightWhite = brightWhite
    }

    /// The 16 colors in ANSI index order (0 = black … 15 = bright white).
    public var colors: [TerminalColor] {
        [
            black, red, green, yellow, blue, magenta, cyan, white,
            brightBlack, brightRed, brightGreen, brightYellow, brightBlue, brightMagenta, brightCyan, brightWhite,
        ]
    }
}

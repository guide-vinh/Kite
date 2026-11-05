import Foundation

/// Resolves a `TerminalColor` to RGB at render time (ADR 0031 D5): indices 0–15 from the theme, 16–231 the xterm
/// 6×6×6 colour cube, 232–255 the 24 greys, truecolor as is, `.default` from the theme's default for the role.
/// Pure and cheap; the screen never stores resolved colours.
public struct TerminalPalette: Sendable {
    /// The numbers of the xterm 256-colour formula (xterm `ctlseqs` "256 colours", ADR 0031 D5).
    enum Formula {
        /// Theme colours: indices 0 ..< 16.
        static let themeColorCount = 16
        /// First index of the colour cube.
        static let cubeFirst = 16
        /// Last index of the colour cube.
        static let cubeLast = 231
        /// Steps per channel of the cube (index = 16 + 36·r + 6·g + b).
        static let cubeSide = 6
        /// Channel values of the cube steps 0 … 5.
        static let cubeLevels: [UInt8] = [0, 95, 135, 175, 215, 255]
        /// First index of the grey ramp.
        static let greyFirst = 232
        /// Channel value of the first grey.
        static let greyBase = 8
        /// Channel step between greys.
        static let greyStep = 10
    }

    /// The 16 theme colours, always exactly `Formula.themeColorCount`.
    public let ansi: [TerminalRGB]
    public let foreground: TerminalRGB
    public let background: TerminalRGB

    /// A palette from the theme's 16 colours and its default foreground and background. An `ansi` array of another
    /// size never traps: extra entries are ignored, and missing entries take the default `foreground` colour (so
    /// text in a missing slot stays readable on the default background).
    public init(ansi: [TerminalRGB], foreground: TerminalRGB, background: TerminalRGB) {
        var colors = Array(ansi.prefix(Formula.themeColorCount))
        colors.append(contentsOf: repeatElement(foreground, count: Formula.themeColorCount - colors.count))
        self.ansi = colors
        self.foreground = foreground
        self.background = background
    }

    public func resolve(_ color: TerminalColor, role: TerminalColorRole) -> TerminalRGB {
        switch color {
        case .default:
            role == .background ? background : foreground
        case let .indexed(index):
            indexed(Int(index))
        case let .rgb(red, green, blue):
            TerminalRGB(red: red, green: green, blue: blue)
        }
    }

    private func indexed(_ index: Int) -> TerminalRGB {
        if index < Formula.cubeFirst {
            return ansi[index]
        }
        if index <= Formula.cubeLast {
            let cube = index - Formula.cubeFirst
            let side = Formula.cubeSide
            return TerminalRGB(
                red: Formula.cubeLevels[cube / (side * side)],
                green: Formula.cubeLevels[cube / side % side],
                blue: Formula.cubeLevels[cube % side]
            )
        }
        let grey = UInt8(Formula.greyBase + Formula.greyStep * (index - Formula.greyFirst))
        return TerminalRGB(red: grey, green: grey, blue: grey)
    }
}

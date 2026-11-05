import TerminalCore

extension TerminalRGB {
    /// Rec. 709 luma weights of the red, green and blue channels.
    private static let redWeight = 0.2126
    private static let greenWeight = 0.7152
    private static let blueWeight = 0.0722

    /// Approximate brightness, 0 (black) … 1 (white), from the 8-bit channels with the Rec. 709 weights.
    var luma: Double {
        (Self.redWeight * Double(red) + Self.greenWeight * Double(green) + Self.blueWeight * Double(blue))
            / Self.channelMax
    }

    /// Whichever of `first` and `second` differs more in brightness from this colour (text drawn on it); `first` on
    /// a tie.
    func contrasting(_ first: TerminalRGB, _ second: TerminalRGB) -> TerminalRGB {
        abs(second.luma - luma) > abs(first.luma - luma) ? second : first
    }
}

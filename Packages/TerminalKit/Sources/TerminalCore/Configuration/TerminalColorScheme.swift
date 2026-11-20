import Foundation

/// Whether the terminal's colours are dark or light, as the colour-scheme report (`CSI ? 997 ; 1|2 n`, DEC mode
/// 2031) tells a program. It is derived from the default background the host reports for OSC 11
/// (`TerminalReportColors.background`), so the scheme and the OSC 11 answer never disagree, also with a dark theme
/// chosen under a light macOS appearance.
public enum TerminalColorScheme: Sendable, Equatable {
    case dark
    case light

    /// Dark when white text on `background` has more contrast than black text (WCAG 2 relative luminance below the
    /// point where both contrast ratios are equal), else light.
    public init(background: TerminalRGB) {
        self = Self.relativeLuminance(of: background) < Self.equalContrastLuminance ? .dark : .light
    }

    /// WCAG 2 flare term of a contrast ratio, `(L1 + 0.05) / (L2 + 0.05)`.
    private static let flare = 0.05
    /// The luminance `L` where white and black text contrast equally: `(1 + f) / (L + f) == (L + f) / f`, so
    /// `L = sqrt((1 + f) * f) - f` ≈ 0.179.
    static let equalContrastLuminance = ((1 + flare) * flare).squareRoot() - flare

    /// sRGB → linear (IEC 61966-2-1) and the Rec. 709 / WCAG 2 luminance weights.
    private static let linearThreshold = 0.04045
    private static let linearSlope = 12.92
    private static let gammaOffset = 0.055
    private static let gamma = 2.4
    private static let redWeight = 0.2126
    private static let greenWeight = 0.7152
    private static let blueWeight = 0.0722
    private static let channelMax = 255.0

    /// WCAG 2 relative luminance, 0 (black) … 1 (white).
    static func relativeLuminance(of color: TerminalRGB) -> Double {
        redWeight * linear(color.red) + greenWeight * linear(color.green) + blueWeight * linear(color.blue)
    }

    private static func linear(_ channel: UInt8) -> Double {
        let value = Double(channel) / channelMax
        return value <= linearThreshold ? value / linearSlope : pow((value + gammaOffset) / (1 + gammaOffset), gamma)
    }
}

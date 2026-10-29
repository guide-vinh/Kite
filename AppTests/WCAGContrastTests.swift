@testable import Kite
import Testing

/// The contrast helper itself, against known WCAG values.
struct WCAGContrastTests {
    private let white = RGBA(hex: 0xFFFFFF)
    private let black = RGBA(hex: 0x000000)

    @Test func blackOnWhiteIsTwentyOne() {
        #expect(abs(WCAGContrast.ratio(black, white) - 21) < 0.001)
        #expect(WCAGContrast.ratio(white, black) == WCAGContrast.ratio(black, white))
    }

    @Test func sameColorIsOne() {
        #expect(WCAGContrast.ratio(white, white) == 1)
    }

    @Test func gray777OnWhiteIsJustBelowTheTextThreshold() {
        let ratio = WCAGContrast.ratio(RGBA(hex: 0x777777), white)
        #expect(abs(ratio - 4.48) < 0.01)
        #expect(ratio < WCAGContrast.text)
    }

    @Test func gray767676OnWhiteIsTheSmallestPassingGray() {
        #expect(WCAGContrast.ratio(RGBA(hex: 0x767676), white) >= WCAGContrast.text)
    }

    @Test func luminanceUsesTheSRGBLinearization() {
        #expect(WCAGContrast.relativeLuminance(white) == 1)
        #expect(WCAGContrast.relativeLuminance(black) == 0)
        // Mid gray #808080: ((0.502 + 0.055) / 1.055) ^ 2.4 ≈ 0.2159.
        #expect(abs(WCAGContrast.relativeLuminance(RGBA(hex: 0x808080)) - 0.2159) < 0.0005)
    }

    @Test func compositingHalfBlackOverWhiteGivesMidGray() {
        let result = WCAGContrast.composite(RGBA(red: 0, green: 0, blue: 0, alpha: 0.5), over: white)
        #expect(result == RGBA(red: 0.5, green: 0.5, blue: 0.5))
        let flattened = WCAGContrast.flatten([white, RGBA(red: 0, green: 0, blue: 0, alpha: 0.5)])
        #expect(flattened == RGBA(red: 0.5, green: 0.5, blue: 0.5))
    }

    @Test func translucentForegroundIsMeasuredOnItsBackdrop() {
        // labelColor-like #000000D9 on white composites to #262626 (≈ 15.1:1).
        let ratio = WCAGContrast.ratio(foreground: RGBA(red: 0, green: 0, blue: 0, alpha: 0.85), layers: [white])
        #expect(abs(ratio - 15.1) < 0.2)
    }

    @Test func swiftTermDimBlendsHalfwayToTheBackground() {
        // Pure black dimmed on white is 50 % grey (≈ #808080): the ≈ 3.98:1 ceiling for dim text on white.
        let dim = WCAGContrast.swiftTermDim(black, on: white)
        #expect(dim == RGBA(red: 0.5, green: 0.5, blue: 0.5))
        #expect(abs(WCAGContrast.ratio(dim, white) - 3.98) < 0.01)
    }

    @Test func thresholdsAreTheWCAGValues() {
        #expect(WCAGContrast.text == 4.5)
        #expect(WCAGContrast.nonText == 3)
        #expect(WCAGContrast.terminalDefault == 7)
    }
}

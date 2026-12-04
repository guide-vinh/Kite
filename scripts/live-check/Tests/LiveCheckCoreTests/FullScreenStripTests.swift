import CoreGraphics
import LiveCheckCore
import Testing

/// TT.fullscreen's judge: a tab-strip element in full screen is clear only inside the window, hit by the hit test and
/// under no other window of the copy (the 40 pt title band of IDLE-20261204-2235 was such a window).
struct FullScreenStripTests {
    private static let window = CGRect(x: 0, y: 33, width: 1512, height: 949)
    private static let pill = CGRect(x: 120, y: 39, width: 110, height: 28)

    @Test func aPillInsideTheWindowThatTakesTheHitIsClear() {
        let strip = FullScreenStrip(
            name: "panel pill", frame: Self.pill, window: Self.window, hitLandsOnIt: true, coveringWindows: []
        )
        #expect(strip.isClear)
        #expect(strip.readout.contains("hit lands on it, no window over it"))
    }

    @Test func theTitleBandOverThePillIsNotClear() {
        let band = CGRect(x: 0, y: 33, width: 1512, height: 40)
        let strip = FullScreenStrip(
            name: "panel pill", frame: Self.pill, window: Self.window, hitLandsOnIt: false, coveringWindows: [band]
        )
        #expect(!strip.isClear)
        #expect(strip.readout.contains("hit lands elsewhere"))
        #expect(strip.readout.contains("under (0,33 1512×40)"))
    }

    @Test func aMissingOrOutsideFrameIsNotClear() {
        let missing = FullScreenStrip(
            name: "pill", frame: nil, window: Self.window, hitLandsOnIt: true, coveringWindows: []
        )
        #expect(!missing.isClear)
        let above = CGRect(x: 120, y: 10, width: 110, height: 28)
        let outside = FullScreenStrip(
            name: "pill", frame: above, window: Self.window, hitLandsOnIt: true, coveringWindows: []
        )
        #expect(!outside.insideWindow && !outside.isClear)
    }
}

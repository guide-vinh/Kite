import AppKit
@testable import Kite
import Testing

/// Double-⇧ detection (pure, with a scripted clock): two quick Shift taps fire once; slow taps, a held Shift, a key
/// between the taps or Shift with another modifier do not.
@MainActor
struct DoubleShiftDetectorTests {
    /// Well inside `Timing.doubleShiftInterval`.
    private static let quick: TimeInterval = 0.05
    /// Longer than `Timing.doubleShiftInterval`.
    private static let slow: TimeInterval = 0.6

    /// The detector over a clock the test moves by hand (seconds).
    @MainActor
    private final class Harness {
        var now: TimeInterval = 100
        private(set) var detector = DoubleShiftDetector(interval: Timing.doubleShiftInterval, now: { 0 })

        init() {
            detector = DoubleShiftDetector(interval: Timing.doubleShiftInterval) { [unowned self] in now }
        }

        func handle(_ input: DoubleShiftDetector.Input) -> Bool {
            detector.handle(input)
        }

        /// Shift down, `hold`, Shift up, then `gap`; returns whether the release fired (a press never fires).
        func tap(hold: TimeInterval = quick, gap: TimeInterval = quick) -> Bool {
            let downFired = handle(.modifiersChanged(.shift))
            now += hold
            let upFired = handle(.modifiersChanged([]))
            now += gap
            #expect(!downFired)
            return upFired
        }
    }

    @Test func twoQuickTapsFire() {
        let harness = Harness()
        #expect(!harness.tap())
        #expect(harness.tap())
    }

    @Test func slowTapsDoNotFire() {
        let harness = Harness()
        #expect(!harness.tap(gap: Self.slow))
        #expect(!harness.tap(gap: Self.slow))
        #expect(!harness.tap())
        #expect(harness.tap(), "two quick taps after slow ones still fire")
    }

    @Test func aKeyBetweenTheTapsCancels() {
        let harness = Harness()
        #expect(!harness.tap())
        #expect(!harness.handle(.keyDown))
        #expect(!harness.tap())
        #expect(harness.tap(), "the tap after the key starts a new pair")
    }

    @Test func shiftWithAnotherModifierDoesNotCount() {
        let harness = Harness()
        #expect(!harness.tap())
        #expect(!harness.handle(.modifiersChanged(.shift)))
        #expect(!harness.handle(.modifiersChanged([.shift, .command])))
        #expect(!harness.handle(.modifiersChanged(.shift)))
        #expect(!harness.handle(.modifiersChanged([])), "⇧⌘ released: not a tap")
        #expect(!harness.tap(), "the pair was cancelled: this is a first tap")
        #expect(!harness.handle(.modifiersChanged(.option)))
        #expect(!harness.handle(.modifiersChanged([.option, .shift])))
        #expect(!harness.handle(.modifiersChanged(.shift)), "⌥ released while ⇧ is held")
        #expect(!harness.handle(.modifiersChanged([])), "⌥⇧ is not a tap")
        #expect(!harness.tap(), "and it cancelled the pair again")
    }

    @Test func holdingShiftDoesNotCount() {
        let harness = Harness()
        #expect(!harness.tap())
        #expect(!harness.tap(hold: Self.slow))
        #expect(!harness.tap(hold: Self.slow))
        #expect(!harness.tap())
        #expect(harness.tap())
    }

    @Test func threeTapsFireOnce() {
        let harness = Harness()
        #expect(!harness.tap())
        #expect(harness.tap())
        #expect(!harness.tap(), "the third tap starts a new pair")
    }

    @Test func shiftHeldForACapitalLetterIsNotATap() {
        let harness = Harness()
        #expect(!harness.tap())
        #expect(!harness.handle(.modifiersChanged(.shift)))
        #expect(!harness.handle(.keyDown))
        harness.now += Self.quick
        #expect(!harness.handle(.modifiersChanged([])))
        #expect(!harness.tap())
        #expect(harness.tap())
    }

    @Test func capsLockAndTheNumericPadFlagAreIgnored() {
        let harness = Harness()
        #expect(!harness.handle(.modifiersChanged([.shift, .capsLock])))
        harness.now += Self.quick
        #expect(!harness.handle(.modifiersChanged(.capsLock)))
        harness.now += Self.quick
        #expect(!harness.handle(.modifiersChanged([.shift, .numericPad])))
        harness.now += Self.quick
        #expect(harness.handle(.modifiersChanged([])))
    }
}

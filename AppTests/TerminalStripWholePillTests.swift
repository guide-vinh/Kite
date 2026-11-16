import CoreGraphics
@testable import Kite
import Testing

/// UX2-02 review: in the overflowing terminal strip no pill is ever shown cut at rest. Every shown pill lies wholly
/// inside the viewport, and no edge fade is drawn over it (a fade over a whole, outlined pill read as a cut pill);
/// the fades show only while the strip scrolls between two resting positions.
struct TerminalStripWholePillTests {
    @Test(arguments: TerminalTabStripOverflowTests.cases, [3, 7, 14])
    func atRestEveryShownPillIsWholeAndUnfaded(_ test: TerminalTabStripOverflowTests.Case, count: Int) {
        let strip = test.strip(count: count)
        guard strip.tabsOverflow else {
            return
        }
        for first in 0 ... strip.maximumFirstIndex {
            let offset = strip.offset(firstIndex: first)
            #expect(strip.isResting(offset: offset), "\(test.name) \(count) at \(first)")
            for index in strip.visibleRange(firstIndex: first) {
                // Pills of their own widths (step 50 W5); here all at the overflow width.
                let leading = strip.pillStart(index) - offset
                let trailing = leading + strip.pillWidth(index)
                #expect(leading >= -Layout.measureTolerance, "\(test.name) pill \(index) cut on the leading side")
                #expect(trailing <= strip.viewportWidth + Layout.measureTolerance, "pill \(index) cut: \(trailing)")
            }
        }
        #expect(strip.isResting(offset: nil), "the first layout rests")
    }

    @Test(arguments: TerminalTabStripOverflowTests.cases)
    func betweenRestingPositionsTheStripIsScrolling(_ test: TerminalTabStripOverflowTests.Case) {
        let strip = test.strip(count: 14)
        guard strip.tabsOverflow, strip.maximumFirstIndex > 0 else {
            return
        }
        #expect(!strip.isResting(offset: strip.pillStart(1) / 2))
        #expect(!strip.isResting(offset: strip.offset(firstIndex: 1) + 3))
    }
}

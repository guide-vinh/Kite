import CoreGraphics
@testable import Kite
import Testing

/// Step 50 W5 (FR-TERM-80, FR-TERM-81): terminal pills fit their titles. A pill is its natural width (title, marks,
/// close button, insets) within a floor (64 pt at Medium) and a maximum (220 pt); long titles shrink to 120 pt before
/// the strip scrolls, so short titles ("Kite", "Tests") leave no dead room and more tabs fit before the overflow; in
/// overflow the pills keep their own widths (at most 120 pt) in a viewport of whole pills. Pure layout math.
struct TerminalPillFitTests {
    typealias Case = TerminalTabStripOverflowTests.Case

    private static let floor: CGFloat = 64
    private static let minimum: CGFloat = 120
    private static let maximum: CGFloat = 220

    private func layout(available: CGFloat, naturals: [CGFloat], buttons: CGFloat = 36) -> TerminalTabStripLayout {
        TerminalTabStripLayout(
            available: available, naturalWidths: naturals, floor: Self.floor, minimumTabWidth: Self.minimum,
            maximumTabWidth: Self.maximum, newTabWidth: buttons, spacing: 2
        )
    }

    /// A strip of `naturals` in the case's header (`TerminalStripModels`: the strip's own tokens and buttons).
    private func strip(_ test: Case, naturals: [CGFloat]) -> TerminalTabStripOverflow {
        let available = (test.headerWidth * test.scale.factor).rounded()
            - 2 * test.scale.length(Layout.terminalHeaderLeadingInset)
        return TerminalStripModels.strip(
            available: available, naturalWidths: naturals.map { ($0 * test.scale.factor).rounded() }, scale: test.scale
        )
    }

    // MARK: Inline

    @Test func shortTitlesKeepTheirWidthAndLongOnesShareTheRest() {
        // 336 − 36 − 4 = 296 for the pills: 70 + 120 + 120 = 310 does not fit, so they scroll. With 376 (336 for the
        // pills) the two long ones share 336 − 70 = 266: 133 each.
        #expect(layout(available: 336, naturals: [70, 300, 400]).tabsOverflow)
        let fits = layout(available: 376, naturals: [70, 300, 400])
        #expect(!fits.tabsOverflow)
        #expect(fits.tabMaximumWidth == 133)
        #expect([70, 300, 400].map(fits.width(ofNatural:)) == [70, 133, 133])
    }

    @Test func aShortTitleIsNotPaddedAndAVeryShortOneGetsTheFloor() {
        let roomy = layout(available: 2000, naturals: [30, 90, 500])
        #expect(roomy.tabMaximumWidth == Self.maximum)
        #expect([30, 90, 500].map(roomy.width(ofNatural:)) == [Self.floor, 90, Self.maximum])
    }

    /// With every title longer than the maximum, the rule is the step 42 one (`init(count:)`).
    @Test(arguments: [100, 300, 500, 636, 700, 1200], [1, 3, 5, 6, 9])
    func longTitlesMatchTheEqualPillRule(available: CGFloat, count: Int) {
        let fitted = TerminalTabStripLayout(
            available: available, naturalWidths: Array(repeating: 400, count: count), floor: Self.minimum,
            minimumTabWidth: Self.minimum, maximumTabWidth: Self.maximum, newTabWidth: 36, spacing: 2
        )
        let equal = TerminalTabStripLayout(
            available: available, count: count, minimumTabWidth: Self.minimum, maximumTabWidth: Self.maximum,
            newTabWidth: 36, spacing: 2
        )
        #expect(fitted.tabsOverflow == equal.tabsOverflow)
        #expect(fitted.tabMaximumWidth == equal.tabMaximumWidth)
    }

    @Test(arguments: [[CGFloat](), [50], [80, 90, 400, 130], [500, 500, 70, 64, 300]], [200, 500, 900])
    func inlinePillsAlwaysFitTheirRoom(naturals: [CGFloat], available: CGFloat) {
        let result = layout(available: available, naturals: naturals)
        guard !result.tabsOverflow else {
            return
        }
        let row = naturals.map(result.width(ofNatural:)).reduce(0, +) + 2 * CGFloat(max(0, naturals.count - 1))
        #expect(row + 36 <= available + Layout.measureTolerance, "\(naturals) in \(available)")
    }

    /// The minimum window at Medium: three short tabs ("Kite", "Tests", …, about 80 pt each with their marks) fit
    /// inline where three 120 pt slots scrolled; a fourth scrolls.
    @Test func moreShortTabsFitBeforeTheStripScrolls() {
        let test = TerminalTabStripOverflowTests.cases[0]
        let short: [CGFloat] = [78, 80, 82]
        #expect(!strip(test, naturals: short).tabsOverflow)
        #expect(test.strip(count: 3).tabsOverflow, "three equal 120 pt pills scroll there")
        #expect(strip(test, naturals: short + [80]).tabsOverflow)
    }

    // MARK: Overflow

    /// Item 0 and the fit together: in the minimum window, any titles show at least two whole pills while scrolling
    /// (every scrolling pill is at most the 120 pt overflow width), at Medium and Extra Large, English and Vietnamese.
    @Test(arguments: [TerminalTabStripOverflowTests.cases[0], TerminalTabStripOverflowTests.cases[1]], ["en", "vi"])
    func theMinimumWindowShowsAtLeastTwoWholePills(_ test: Case, language: String) throws {
        let widths = try #require(TerminalTabStripOverflowTests.naturalWidths[language])
        for count in 3 ... 9 {
            let naturals = (0 ..< count).map { widths[$0 % widths.count] }
            let model = strip(test, naturals: naturals)
            try #require(model.tabsOverflow, "\(count)")
            for first in 0 ... model.maximumFirstIndex {
                #expect(model.visibleRange(firstIndex: first).count >= 2, "\(test.name) \(language) \(count) @\(first)")
            }
        }
    }

    @Test(arguments: TerminalTabStripOverflowTests.cases)
    func scrollingPillsAreWholeAtEveryRestingPosition(_ test: Case) {
        let naturals: [CGFloat] = [70, 300, 90, 64, 150, 80, 400, 100, 75, 66, 300, 120, 95, 88]
        let model = strip(test, naturals: naturals)
        guard model.tabsOverflow else {
            return
        }
        for first in 0 ... model.maximumFirstIndex {
            let offset = model.offset(firstIndex: first)
            #expect(model.isResting(offset: offset))
            let visible = model.visibleRange(firstIndex: first)
            #expect(!visible.isEmpty)
            for index in visible {
                #expect(model.pillStart(index) >= offset)
                #expect(model.pillStart(index) + model.pillWidth(index) <= offset + model.shownWidth(firstIndex: first))
            }
            #expect(model.shownWidth(firstIndex: first) <= model.viewportWidth)
            // The next pill would not fit the viewport whole.
            if visible.upperBound < naturals.count {
                let end = model.pillStart(visible.upperBound) + model.pillWidth(visible.upperBound)
                #expect(end - offset > model.viewportWidth)
            }
            #expect(model.restingFirstIndex(offset: offset) == first)
        }
        // Every pill can be revealed, and the last resting position shows the last pill.
        #expect(model.visibleRange(firstIndex: model.maximumFirstIndex).upperBound == naturals.count)
        for index in naturals.indices {
            #expect(model.visibleRange(firstIndex: model.firstIndex(revealing: index, from: 0)).contains(index))
        }
    }

    @Test func scrollingPillsKeepTheirOwnWidthUpToTheOverflowWidth() {
        let model = TerminalTabStripOverflow(
            available: 400, naturalWidths: [70, 300, 90, 64, 150, 40], floor: Self.floor, minimumTabWidth: Self.minimum,
            maximumTabWidth: Self.maximum, buttonsWidth: 92, compactButtonsWidth: 78, overflowButtonWidth: 26,
            spacing: 2
        )
        #expect(model.tabsOverflow)
        #expect((0 ..< 6).map(model.pillWidth) == [70, 120, 90, 64, 120, 64])
        #expect((0 ... 6).map(model.pillStart) == [0, 72, 194, 286, 352, 474, 540])
        // Room 400 − 78 − 26 = 296: pills 0–2 (284), 1–3 (278), 2–4 (278), 3–5 (252): the viewport is the widest, 284.
        #expect(model.viewportWidth == 284)
        #expect(model.visibleRange(firstIndex: 0) == 0 ..< 3)
        #expect(model.visibleRange(firstIndex: 1) == 1 ..< 4)
        #expect(model.visibleRange(firstIndex: 3) == 3 ..< 6)
        #expect(model.maximumFirstIndex == 3)
        #expect(model.shownWidth(firstIndex: 3) == 252)
        // The content ends with room for the last resting position: 286 + 284 = 570, the row is 538.
        #expect(model.trailingPadding == 32)
        #expect(model.anchorX(firstIndex: 3) == 1)
        #expect(model.restingFirstIndex(offset: 200) == 2)
    }

    /// The compact buttons' room is used only while scrolling: the overflow decision keeps the chevron's room.
    @Test func theChevronsRoomCountsInlineOnly() {
        let make = { (available: CGFloat) in
            TerminalTabStripOverflow(
                available: available, count: 2, minimumTabWidth: 120, maximumTabWidth: 220, buttonsWidth: 92,
                compactButtonsWidth: 78, overflowButtonWidth: 26, spacing: 2
            )
        }
        #expect(!make(92 + 242).tabsOverflow)
        let scrolling = make(92 + 241)
        #expect(scrolling.tabsOverflow)
        // 333 − 78 − 26 = 229: one whole pill.
        #expect(scrolling.visibleCount == 1)
    }
}

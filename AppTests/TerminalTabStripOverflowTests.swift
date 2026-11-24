import CoreGraphics
@testable import Kite
import Testing

/// Brief 42 Peer 6: the terminal strip never draws a pill cut at rest. Pills shrink to their minimum width (titles
/// truncated) before the strip scrolls; in overflow the viewport is a whole number of minimum-width pills, resting
/// positions are pill boundaries, and only an edge past which pills are hidden fades. Widths are the header's scaled
/// tokens at Medium and Extra Large (`UIScale`); the narrow header is the minimum window's terminal header (362 pt at
/// Medium in `mw-medium-min-vi`, the window's minimum width scaling with the text size), the wide one a 1600 pt
/// window's. Step 50 W5: while the pills scroll the agent chevron hides, so the header's buttons take their compact
/// room (`compactButtons`); the minimum window then still shows two whole pills (the chevron had cost one, x5a). The
/// pills here are all longer than the overflow width (equal pills, `init(count:)`); pills fitted to shorter titles
/// are `TerminalPillFitTests`.
struct TerminalTabStripOverflowTests {
    struct Case: CustomTestStringConvertible, Sendable {
        let name: String
        let scale: UIScale
        /// The header's width before its insets, at Medium.
        let headerWidth: CGFloat

        var testDescription: String {
            name
        }

        func strip(count: Int) -> TerminalTabStripOverflow {
            let available = (headerWidth * scale.factor).rounded() - 2 * scale.length(Layout.terminalHeaderLeadingInset)
            return TerminalTabStripOverflow(
                available: available,
                count: count,
                minimumTabWidth: scale.length(Layout.terminalTabMinWidth),
                maximumTabWidth: scale.length(Layout.terminalTabMaxWidth),
                buttonsWidth: scale.length(Layout.terminalHeaderButtonsWidth),
                compactButtonsWidth: compactButtons,
                overflowButtonWidth: overflowButton,
                spacing: scale.length(Layout.terminalPillSpacing)
            )
        }

        var minimum: CGFloat {
            scale.length(Layout.terminalTabMinWidth)
        }

        var spacing: CGFloat {
            scale.length(Layout.terminalPillSpacing)
        }

        /// The header buttons' room while the pills scroll (no agent chevron, step 50 W5).
        var compactButtons: CGFloat {
            scale.length(Layout.terminalHeaderCompactButtonsWidth)
        }

        /// The overflow button's room, with its gap.
        var overflowButton: CGFloat {
            scale.length(Layout.terminalHeaderOverflowButtonWidth)
        }
    }

    static let narrowHeader: CGFloat = 362
    static let wideHeader: CGFloat = 1200
    static let cases = [
        Case(name: "min-medium", scale: .medium, headerWidth: narrowHeader),
        Case(name: "min-extraLarge", scale: UIScale(factor: TextScale.extraLargeFactor), headerWidth: narrowHeader),
        Case(name: "wide-medium", scale: .medium, headerWidth: wideHeader),
        Case(name: "wide-extraLarge", scale: UIScale(factor: TextScale.extraLargeFactor), headerWidth: wideHeader),
    ]
    /// Natural pill widths (title plus insets) for English and Vietnamese titles: short, and longer than the maximum.
    static let naturalWidths: [String: [CGFloat]] = [
        "en": [96, 140, 180, 260, 300, 120, 90],
        "vi": [150, 230, 320, 410, 280, 360, 250],
    ]

    @Test(arguments: cases, [3, 7])
    func overflowsOnlyWhenMinimumPillsDoNotFit(_ test: Case, count: Int) {
        let strip = test.strip(count: count)
        let available = (test.headerWidth * test.scale.factor).rounded()
            - 2 * test.scale.length(Layout.terminalHeaderLeadingInset)
        let room = available - test.scale.length(Layout.terminalHeaderButtonsWidth)
        let minimumRow = CGFloat(count) * test.minimum + CGFloat(count - 1) * test.spacing
        #expect(strip.tabsOverflow == (minimumRow > room))
        #expect(strip.tabsOverflow == strip.layout.tabsOverflow)
        if !strip.tabsOverflow {
            #expect(strip.visibleCount == count)
            #expect(!strip.hidesLeadingEdge(firstIndex: 0))
            #expect(!strip.hidesTrailingEdge(firstIndex: 0))
            #expect(!strip.showsOverflowButton(firstIndex: 0))
        }
    }

    @Test func expectedModesAtTheMeasuredWidths() {
        #expect(Self.cases[0].strip(count: 3).tabsOverflow)
        #expect(Self.cases[0].strip(count: 3).visibleCount == 2)
        #expect(Self.cases[1].strip(count: 3).tabsOverflow)
        #expect(Self.cases[1].strip(count: 3).visibleCount == 2)
        #expect(!Self.cases[2].strip(count: 7).tabsOverflow)
        #expect(!Self.cases[3].strip(count: 7).tabsOverflow)
        #expect(Self.cases[1].strip(count: 7).maximumFirstIndex == 5)
    }

    /// Before overflowing, every pill (its natural width clamped like `ChipWidthModifier`) fits with the buttons.
    @Test(arguments: cases, ["en", "vi"])
    func inlinePillsFitBeforeTheStripScrolls(_ test: Case, language: String) throws {
        let widths = try #require(Self.naturalWidths[language])
        for count in [3, 7] {
            let strip = test.strip(count: count)
            guard !strip.tabsOverflow else {
                continue
            }
            let scaled = widths.prefix(count).map { ($0 * test.scale.factor).rounded() }
            let pills = scaled.map { max(test.minimum, min(strip.layout.tabMaximumWidth, $0)) }
            let row = pills.reduce(0, +) + CGFloat(count - 1) * test.spacing
            let available = (test.headerWidth * test.scale.factor).rounded()
                - 2 * test.scale.length(Layout.terminalHeaderLeadingInset)
            #expect(row + test.scale.length(Layout.terminalHeaderButtonsWidth) <= available)
        }
    }

    @Test(arguments: cases, [3, 7])
    func viewportIsAWholeNumberOfPills(_ test: Case, count: Int) {
        let strip = test.strip(count: count)
        guard strip.tabsOverflow else {
            return
        }
        #expect(strip.visibleCount >= 1)
        #expect(strip.visibleCount < count)
        let pills = CGFloat(strip.visibleCount)
        #expect(strip.viewportWidth == pills * test.minimum + (pills - 1) * test.spacing)
        // One more pill would not fit before the overflow button and the buttons.
        let available = (test.headerWidth * test.scale.factor).rounded()
            - 2 * test.scale.length(Layout.terminalHeaderLeadingInset)
        // While the pills scroll the buttons take their compact room (step 50 W5).
        let room = available - test.compactButtons - test.overflowButton
        #expect(strip.viewportWidth <= room)
        #expect(strip.viewportWidth + test.spacing + test.minimum > room)
    }

    /// At every resting position (and wherever a scroll comes to rest), each pill is wholly inside the viewport or
    /// wholly outside it.
    @Test(arguments: cases, [3, 7])
    func noVisiblePillIsPartialAtRest(_ test: Case, count: Int) {
        let strip = test.strip(count: count)
        guard strip.tabsOverflow else {
            return
        }
        let offsets = stride(from: -20, through: strip.pillStart(count), by: 7).map { CGFloat($0) }
        for offset in offsets {
            let first = strip.restingFirstIndex(offset: offset)
            let start = strip.offset(firstIndex: first)
            let end = start + strip.viewportWidth
            for index in 0 ..< count {
                let pillStart = strip.pillStart(index)
                let pillEnd = pillStart + strip.pillWidth(index)
                #expect(strip.pillWidth(index) == test.minimum)
                let inside = pillStart >= start && pillEnd <= end
                let outside = pillEnd <= start || pillStart >= end
                #expect(inside || outside, "pill \(index) at offset \(offset)")
                #expect(inside == strip.visibleRange(firstIndex: first).contains(index))
            }
        }
    }

    @Test(arguments: cases, [3, 7])
    func fadesOnlyTheEdgesWithHiddenPills(_ test: Case, count: Int) {
        let strip = test.strip(count: count)
        guard strip.tabsOverflow else {
            return
        }
        let last = strip.maximumFirstIndex
        #expect(last == count - strip.visibleCount)
        #expect(!strip.fadesLeadingEdge(firstIndex: 0, selected: nil))
        #expect(strip.fadesTrailingEdge(firstIndex: 0, selected: nil))
        #expect(strip.fadesLeadingEdge(firstIndex: last, selected: nil))
        #expect(!strip.fadesTrailingEdge(firstIndex: last, selected: nil))
        if last >= 2 {
            #expect(strip.fadesLeadingEdge(firstIndex: 1, selected: nil))
            #expect(strip.fadesTrailingEdge(firstIndex: 1, selected: nil))
        }
    }

    @Test func revealingTheSelectionScrollsTheLeast() {
        let strip = Self.cases[0].strip(count: 7)
        #expect(strip.visibleCount == 2)
        #expect(strip.firstIndex(revealing: 1, from: 0) == 0)
        #expect(strip.firstIndex(revealing: 4, from: 0) == 3)
        #expect(strip.firstIndex(revealing: 2, from: 4) == 2)
        #expect(strip.firstIndex(revealing: 6, from: 0) == 5)
        #expect(strip.firstIndex(revealing: 9, from: 3) == 3)
        // After tabs close, a stale position comes back within range.
        #expect(strip.firstIndex(revealing: 6, from: 12) == 5)
        #expect(strip.clamped(firstIndex: -3) == 0)
    }

    @Test func noRoomForOnePillShowsNoPill() {
        let strip = TerminalTabStripOverflow(
            available: 150, count: 3, minimumTabWidth: 120, maximumTabWidth: 220, buttonsWidth: 78,
            overflowButtonWidth: 26, spacing: 2
        )
        #expect(strip.tabsOverflow)
        #expect(strip.visibleCount == 0)
        #expect(strip.viewportWidth == 0)
        #expect(strip.visibleRange(firstIndex: 0).isEmpty)
        #expect(strip.firstIndex(revealing: 2, from: 0) == 0)
        #expect(strip.hiddenIndices(firstIndex: 0) == [0, 1, 2], "the overflow menu still reaches every tab")
        #expect(strip.showsOverflowButton(firstIndex: 0))
    }
}

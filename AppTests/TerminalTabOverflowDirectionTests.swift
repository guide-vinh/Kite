import CoreGraphics
import Foundation
@testable import Kite
import Testing

/// Brief 43 Peer 5 item 9 (`p-tabs-overflow-*`, Peer 3's report): the overflow button pointed right ("»N") even when
/// every hidden pill was on the left. Now each button shows the side its pills are hidden on: "«N" for the left, "»N"
/// for the right; with room for a second button (the space after the viewport's whole pills is at least a button)
/// the left one has its own slot before the viewport, otherwise one button after the viewport lists both sides
/// ("»N" with N both sides' pills, brief 43 Peer 8). The step 42 geometry is kept: the same viewport of whole pills
/// (`TerminalTabStripOverflowTests`), and with the extra slot everything still fits the header. VoiceOver labels in
/// English and Vietnamese.
struct TerminalTabOverflowDirectionTests {
    typealias Case = TerminalTabStripOverflowTests.Case

    /// The minimum window at Medium: the viewport takes all the room after one button (no leading slot).
    private static let narrow = TerminalTabStripOverflowTests.cases[0].strip(count: 7)
    /// A 900 pt header with 14 tabs: 6 visible pills and 50 pt left after them, room for the leading slot.
    private static let roomy = TerminalTabOverflowButtonTests.roomy

    private func indices(_ button: TerminalTabOverflowButton?) -> [Int] {
        button?.indices ?? []
    }

    @Test func narrowStripShowsOneButtonPointingWhereThePillsAre() throws {
        let strip = Self.narrow
        #expect(strip.visibleCount == 2)
        #expect(!strip.reservesLeadingButton)
        // First pills shown: all hidden ones are on the right.
        let start = strip.overflowButtons(firstIndex: 0)
        #expect(start.before == nil)
        #expect(try #require(start.after).direction == .trailing)
        #expect(indices(start.after) == [2, 3, 4, 5, 6])
        // Last pill selected (Peer 3's row 3): all hidden ones are on the left, so the chevron points left.
        let end = strip.overflowButtons(firstIndex: strip.maximumFirstIndex)
        #expect(end.before == nil)
        let left = try #require(end.after)
        #expect(left.direction == .leading)
        #expect(left.leading == [0, 1, 2, 3, 4] && left.trailing.isEmpty)
        // Middle: one button lists both sides, left first.
        let middle = try #require(strip.overflowButtons(firstIndex: 2).after)
        #expect(middle.direction == .both)
        #expect(middle.leading == [0, 1] && middle.trailing == [4, 5, 6])
        // Its label is "»5": one number for both sides, chevron to the right (brief 43 Peer 8).
        #expect(middle.shownCount == 5 && !middle.pointsLeading)
        #expect(left.shownCount == 5 && left.pointsLeading)
        #expect(try #require(start.after).shownCount == 5 && !(try #require(start.after).pointsLeading))
    }

    @Test func roomyStripShowsAButtonOnEachSide() throws {
        let strip = Self.roomy
        #expect(strip.reservesLeadingButton)
        let start = strip.overflowButtons(firstIndex: 0)
        #expect(start.before == nil, "nothing hidden on the left: the slot stays empty")
        #expect(try #require(start.after).direction == .trailing)
        let end = strip.overflowButtons(firstIndex: strip.maximumFirstIndex)
        #expect(end.after == nil)
        let left = try #require(end.before)
        #expect(left.direction == .leading)
        #expect(left.leading == Array(0 ..< strip.maximumFirstIndex))
        let middle = strip.overflowButtons(firstIndex: 3)
        #expect(try #require(middle.before).leading == [0, 1, 2])
        #expect(try #require(middle.after).trailing == Array(3 + strip.visibleCount ..< strip.count))
    }

    /// At every resting position of every case, the buttons list exactly the hidden pills, each once, in strip
    /// order, each on its side; a button shows exactly while its side hides a pill.
    @Test(arguments: TerminalTabStripOverflowTests.cases, [3, 7, 14])
    func buttonsListEveryHiddenPillOnItsSide(_ test: Case, count: Int) {
        let strip = test.strip(count: count)
        for first in 0 ... strip.maximumFirstIndex {
            let visible = strip.visibleRange(firstIndex: first)
            let buttons = strip.overflowButtons(firstIndex: first)
            #expect(indices(buttons.before) + indices(buttons.after) == strip.hiddenIndices(firstIndex: first))
            let all = [buttons.before, buttons.after].compactMap(\.self)
            #expect(all.allSatisfy { $0.leading.allSatisfy { $0 < visible.lowerBound } })
            #expect(all.allSatisfy { $0.trailing.allSatisfy { $0 >= visible.upperBound } })
            #expect((buttons.before == nil && buttons.after == nil) == !strip.showsOverflowButton(firstIndex: first))
            if !strip.reservesLeadingButton {
                #expect(buttons.before == nil)
            }
        }
    }

    /// The leading slot never costs a pill or cuts one: viewport, two buttons and the header buttons fit.
    @Test(arguments: TerminalTabStripOverflowTests.cases, [3, 7, 14])
    func theLeadingSlotFitsBesideTheSameViewport(_ test: Case, count: Int) {
        let strip = test.strip(count: count)
        guard strip.reservesLeadingButton else {
            return
        }
        let available = (test.headerWidth * test.scale.factor).rounded()
            - 2 * test.scale.length(Layout.terminalHeaderLeadingInset)
        // While the pills scroll the header buttons take their compact room (no agent chevron, step 50 W5).
        let used = strip.viewportWidth + 2 * test.overflowButton + test.compactButtons
        #expect(used <= available, "\(test.name), \(count): \(used) > \(available)")
    }

    @Test func labelsInEnglishAndVietnamese() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let en = Locale(identifier: "en")
        let vi = Locale(identifier: "vi")
        let right = try #require(TerminalTabOverflowButton(leading: [], trailing: [4, 5]))
        let left = try #require(TerminalTabOverflowButton(leading: [0], trailing: []))
        let both = try #require(TerminalTabOverflowButton(leading: [0, 1], trailing: [4, 5, 6]))
        #expect(TerminalTabOverflowButton(leading: [], trailing: []) == nil)
        #expect(TerminalTabOverflowLabel.text(for: right, bundle: english, locale: en) == "2 more tabs")
        #expect(TerminalTabOverflowLabel.text(for: left, bundle: english, locale: en) == "1 more tab on the left")
        #expect(TerminalTabOverflowLabel.text(for: both, bundle: english, locale: en)
            == "2 more tabs on the left and 3 more tabs on the right")
        #expect(TerminalTabOverflowLabel.text(for: right, bundle: vietnamese, locale: vi) == "2 tab khác")
        #expect(TerminalTabOverflowLabel.text(for: left, bundle: vietnamese, locale: vi) == "1 tab khác bên trái")
        #expect(TerminalTabOverflowLabel.text(for: both, bundle: vietnamese, locale: vi)
            == "2 tab khác bên trái và 3 tab khác bên phải")
    }
}

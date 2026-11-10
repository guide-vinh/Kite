import CoreGraphics
import Foundation
@testable import Kite
import Testing

/// Brief 42 Peer 6 fix round 1: the overflowing terminal strip's overflow button ("»2") shows exactly while pills are
/// hidden, its menu lists the hidden tabs in order, choosing one selects it and rests with it clear of both fades, and
/// the selected pill is never under a fade. Uses the cases (min-window and wide header, Medium and Extra Large) of
/// `TerminalTabStripOverflowTests`. In overflow every pill is at its minimum width, so the geometry is the same for
/// English and Vietnamese titles; before overflowing (no button) both fit inline
/// (`inlinePillsFitBeforeTheStripScrolls`).
struct TerminalTabOverflowButtonTests {
    typealias Case = TerminalTabStripOverflowTests.Case

    static let cases = TerminalTabStripOverflowTests.cases
    /// A 900 pt header with 14 tabs: several pills visible, so a position clear of both fades exists for any selection.
    static let roomy = TerminalTabStripOverflow(
        available: 884, count: 14, minimumTabWidth: 120, maximumTabWidth: 220, buttonsWidth: 78,
        overflowButtonWidth: 26, spacing: 2
    )

    /// `true` when `selected` is drawn under a fade at `first` (the fade covers only the edge pill).
    private func isUnderFade(_ strip: TerminalTabStripOverflow, selected: Int, first: Int) -> Bool {
        let visible = strip.visibleRange(firstIndex: first)
        let leading = strip.fadesLeadingEdge(firstIndex: first, selected: selected) && selected == visible.lowerBound
        let trailing = strip.fadesTrailingEdge(firstIndex: first, selected: selected)
            && selected == visible.upperBound - 1
        return leading || trailing
    }

    @Test(arguments: cases, [3, 7])
    func buttonShowsExactlyWhilePillsAreHidden(_ test: Case, count: Int) {
        let strip = test.strip(count: count)
        for first in 0 ... strip.maximumFirstIndex {
            let hidden = strip.hiddenIndices(firstIndex: first)
            #expect(strip.showsOverflowButton(firstIndex: first) == !hidden.isEmpty)
            #expect(strip.showsOverflowButton(firstIndex: first) == strip.tabsOverflow)
            #expect(hidden.count == count - strip.visibleRange(firstIndex: first).count)
        }
    }

    @Test(arguments: cases, ["en", "vi"])
    func noButtonWhileThePillsFitInline(_ test: Case, language: String) throws {
        let widths = try #require(TerminalTabStripOverflowTests.naturalWidths[language])
        for count in [3, 7] where !test.strip(count: count).tabsOverflow {
            #expect(widths.count >= count)
            #expect(!test.strip(count: count).showsOverflowButton(firstIndex: 0))
            #expect(test.strip(count: count).hiddenIndices(firstIndex: 0).isEmpty)
        }
    }

    @Test(arguments: [0, 1])
    func hiddenCountAtTheStartMiddleAndEnd(caseIndex: Int) {
        let seven = Self.cases[caseIndex].strip(count: 7)
        #expect(seven.visibleCount == 2)
        #expect(seven.hiddenIndices(firstIndex: 0) == [2, 3, 4, 5, 6])
        #expect(seven.hiddenIndices(firstIndex: 2) == [0, 1, 4, 5, 6])
        #expect(seven.hiddenIndices(firstIndex: 5) == [0, 1, 2, 3, 4])
        let three = Self.cases[caseIndex].strip(count: 3)
        #expect(three.hiddenIndices(firstIndex: 0) == [2])
        #expect(three.hiddenIndices(firstIndex: 1) == [0])
        #expect(Self.cases[2 + caseIndex].strip(count: 7).hiddenIndices(firstIndex: 0).isEmpty, "wide: none hidden")
    }

    @Test(arguments: cases, [3, 7])
    func menuItemsAreTheHiddenTabsInOrder(_ test: Case, count: Int) {
        let strip = test.strip(count: count)
        let names = (0 ..< count).map { "tab \($0)" }
        for first in 0 ... strip.maximumFirstIndex {
            let visible = strip.visibleRange(firstIndex: first)
            let expected = names.indices.filter { !visible.contains($0) }.map { names[$0] }
            #expect(strip.hiddenTabs(names, firstIndex: first) == expected)
        }
    }

    /// Choosing a hidden tab from the menu: the strip rests where it is visible and clear of both fades.
    @Test(arguments: cases, [3, 7])
    func choosingAHiddenTabRevealsItClearOfTheFades(_ test: Case, count: Int) {
        let strip = test.strip(count: count)
        for first in 0 ... strip.maximumFirstIndex {
            for hidden in strip.hiddenIndices(firstIndex: first) {
                let target = strip.firstIndex(revealing: hidden, from: first)
                #expect(strip.visibleRange(firstIndex: target).contains(hidden))
                #expect(!isUnderFade(strip, selected: hidden, first: target), "tab \(hidden) from \(first)")
            }
        }
    }

    @Test func selectedPillIsNeverUnderAFadeForAnySelection() {
        let strips = Self.cases.flatMap { [$0.strip(count: 3), $0.strip(count: 7)] } + [Self.roomy]
        for strip in strips where strip.tabsOverflow {
            for first in 0 ... strip.maximumFirstIndex {
                for selected in strip.visibleRange(firstIndex: first) {
                    #expect(!isUnderFade(strip, selected: selected, first: first))
                }
            }
        }
        // A fade covers part of the edge pill only, never its neighbour.
        let scale = UIScale(factor: TextScale.extraLargeFactor)
        #expect(scale.length(Layout.terminalStripFadeWidth) < scale.length(Layout.terminalTabMinWidth))
    }

    /// With room for three or more pills, revealing rests with the selection away from a fading edge, so both fades
    /// still show where pills are hidden.
    @Test func revealPrefersAPositionClearOfBothEdges() {
        let strip = Self.roomy
        #expect(strip.visibleCount >= 3)
        for current in 0 ... strip.maximumFirstIndex {
            for selected in 0 ..< strip.count {
                let target = strip.firstIndex(revealing: selected, from: current)
                let visible = strip.visibleRange(firstIndex: target)
                #expect(visible.contains(selected))
                #expect(!(strip.hidesLeadingEdge(firstIndex: target) && selected == visible.lowerBound))
                #expect(!(strip.hidesTrailingEdge(firstIndex: target) && selected == visible.upperBound - 1))
            }
        }
        #expect(strip.firstIndex(revealing: 8, from: 0) == 8 - strip.visibleCount + 2)
        #expect(strip.firstIndex(revealing: 4, from: 4) == 3)
    }

    /// The menu's action selects the chosen tab in the view model (the strip then scrolls it into view).
    @MainActor @Test func choosingAMenuItemSelectsThatTab() async throws {
        let fixture = TerminalTestFixture()
        fixture.sessionProvider.queued = (1 ... 7).map { FakeTerminalSession(title: "shell \($0)") }
        await fixture.loader.load()
        let terminal = fixture.makeViewModel()
        await terminal.activate()
        await SnapshotSessions.openTabs(7, in: terminal)
        let strip = Self.cases[0].strip(count: terminal.tabs.count)
        let hidden = strip.hiddenTabs(terminal.tabs, firstIndex: 0)
        #expect(hidden.map(\.id) == terminal.tabs[2...].map(\.id))
        let chosen = try #require(hidden.last)
        terminal.select(id: chosen.id)
        #expect(terminal.selectedTabID == chosen.id)
        terminal.terminateAll()
    }

    @Test func labelsInEnglishAndVietnamese() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let en = Locale(identifier: "en")
        let vi = Locale(identifier: "vi")
        #expect(TerminalTabOverflowLabel.text(hiddenCount: 1, bundle: english, locale: en) == "1 more tab")
        #expect(TerminalTabOverflowLabel.text(hiddenCount: 2, bundle: english, locale: en) == "2 more tabs")
        #expect(TerminalTabOverflowLabel.text(hiddenCount: 1, bundle: vietnamese, locale: vi) == "1 tab khác")
        #expect(TerminalTabOverflowLabel.text(hiddenCount: 5, bundle: vietnamese, locale: vi) == "5 tab khác")
    }
}

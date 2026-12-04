import CoreKit
import Foundation
@testable import Kite
import Testing

/// The editor tabs split into two panes (SPLIT, scenarios A, B10–B12, C1–C4, C6–C10 of
/// docs/slp/handoff/work/split/SCENARIOS.md): ⌘\'s move, drops on a pane's strip and on the area's edges, closing the
/// last tab of a pane, the keyboard's pane, and the per-pane tab keys and bulk closes.
@MainActor
struct EditorPaneTabsTests {
    private typealias Fixture = EditorTabsFixture

    /// `a`, `b`, `c` open, `c` active.
    private func threeTabs() async -> Fixture {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift", "c.swift"])
        return fixture
    }

    private func names(_ fixture: Fixture, _ pane: EditorPane) -> [String] {
        fixture.tabs.tabs(in: pane).map(\.fileName)
    }

    private func shown(_ fixture: Fixture, _ pane: EditorPane) -> String? {
        fixture.tabs.activeTab(in: pane)?.fileName
    }

    // MARK: Moving to the other pane (⌘\, the tab menu)

    @Test func aLoneTabCannotSplit() async throws {
        let fixture = Fixture()
        #expect(!fixture.tabs.canMoveToOtherPane(UUID()), "no tab")
        await fixture.open(["a.swift"])
        let only = try fixture.tab("a.swift").id
        #expect(!fixture.tabs.canMoveToOtherPane(only))
        #expect(await !fixture.tabs.moveToOtherPane(only))
        #expect(!fixture.tabs.isSplit)
    }

    @Test func splittingTheActiveTabShowsItOnTheRightWithTheKeyboard() async throws {
        let fixture = await threeTabs()
        #expect(try await fixture.tabs.moveToOtherPane(fixture.tab("c.swift").id))
        #expect(fixture.tabs.isSplit)
        #expect(names(fixture, .primary) == ["a.swift", "b.swift"])
        #expect(names(fixture, .secondary) == ["c.swift"])
        #expect(fixture.tabs.panes.focusedPane == .secondary)
        #expect(fixture.active == "c.swift")
        #expect(shown(fixture, .primary) == "b.swift", "the left pane shows the moved tab's neighbour")
    }

    @Test func splittingAnotherTabKeepsTheLeftPaneOnItsTab() async throws {
        let fixture = await threeTabs()
        try await fixture.tabs.moveToOtherPane(fixture.tab("a.swift").id)
        #expect(names(fixture, .secondary) == ["a.swift"])
        #expect(shown(fixture, .primary) == "c.swift")
        #expect(fixture.active == "a.swift")
    }

    @Test func movingTheLastTabOfAPaneUnsplitsWithThatTabActive() async throws {
        let fixture = await threeTabs()
        try await fixture.tabs.moveToOtherPane(fixture.tab("c.swift").id)
        #expect(try await fixture.tabs.moveToOtherPane(fixture.tab("c.swift").id))
        #expect(!fixture.tabs.isSplit)
        #expect(fixture.active == "c.swift")
        #expect(fixture.strip.count == 3)
    }

    @Test func aSecondMoveWhileSplitGoesToTheEndOfTheOtherPane() async throws {
        let fixture = await threeTabs()
        try await fixture.tabs.moveToOtherPane(fixture.tab("c.swift").id)
        try await fixture.tabs.activate(fixture.tab("a.swift").id)
        try await fixture.tabs.moveToOtherPane(fixture.tab("a.swift").id)
        #expect(names(fixture, .secondary) == ["c.swift", "a.swift"])
        #expect(names(fixture, .primary) == ["b.swift"])
        #expect(fixture.active == "a.swift" && fixture.tabs.panes.focusedPane == .secondary)
    }

    // MARK: Drops

    @Test func aChipDroppedIntoTheOtherPanesStripLandsAtTheSlot() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift", "c.swift", "d.swift"])
        try await fixture.tabs.moveToOtherPane(fixture.tab("c.swift").id)
        try await fixture.tabs.moveToOtherPane(fixture.tab("d.swift").id) // Left: a b. Right: c d (d active).
        #expect(try await fixture.tabs.move(fixture.tab("a.swift").id, to: .secondary, atSlot: 1))
        #expect(names(fixture, .secondary) == ["c.swift", "a.swift", "d.swift"])
        #expect(names(fixture, .primary) == ["b.swift"])
        #expect(fixture.active == "a.swift")
    }

    @Test func aDropInTheTabsOwnPaneReordersOnlyThere() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift", "c.swift", "d.swift"])
        try await fixture.tabs.moveToOtherPane(fixture.tab("b.swift").id)
        try await fixture.tabs.move(fixture.tab("d.swift").id, to: .secondary, atSlot: 1) // Left a c, right b d.
        #expect(try fixture.tabs.reorder(fixture.tab("d.swift").id, inPaneToSlot: 0))
        #expect(names(fixture, .secondary) == ["d.swift", "b.swift"])
        #expect(names(fixture, .primary) == ["a.swift", "c.swift"])
        #expect(try !fixture.tabs.reorder(fixture.tab("d.swift").id, inPaneToSlot: 1), "its own place")
    }

    @Test func dropsOnTheRightEdgeSplitThere() async throws {
        let fixture = await threeTabs()
        #expect(try await fixture.tabs.dropAtEdge(fixture.tab("a.swift").id, pane: .secondary))
        #expect(names(fixture, .secondary) == ["a.swift"])
        #expect(fixture.active == "a.swift")
    }

    @Test func dropsOnTheLeftEdgeOpenTheLeftSideAndMoveTheOthersRight() async throws {
        let fixture = await threeTabs() // c active.
        #expect(try await fixture.tabs.dropAtEdge(fixture.tab("b.swift").id, pane: .primary))
        #expect(names(fixture, .primary) == ["b.swift"])
        #expect(names(fixture, .secondary) == ["a.swift", "c.swift"])
        #expect(fixture.active == "b.swift" && fixture.tabs.panes.focusedPane == .primary)
        #expect(shown(fixture, .secondary) == "c.swift", "the tab that was shown stays shown")
    }

    @Test func aLoneTabDroppedOnAnEdgeDoesNothing() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift"])
        #expect(try await !fixture.tabs.dropAtEdge(fixture.tab("a.swift").id, pane: .secondary))
        #expect(!fixture.tabs.isSplit)
    }

    @Test func dropsOnAnEdgeWhileSplitGoToThatPane() async throws {
        let fixture = await threeTabs()
        try await fixture.tabs.moveToOtherPane(fixture.tab("c.swift").id)
        #expect(try await fixture.tabs.dropAtEdge(fixture.tab("a.swift").id, pane: .secondary))
        #expect(names(fixture, .secondary) == ["c.swift", "a.swift"])
        #expect(try await fixture.tabs.dropAtEdge(fixture.tab("b.swift").id, pane: .secondary))
        #expect(!fixture.tabs.isSplit, "the left pane's last tab went right: one pane again")
    }

    // MARK: Closing

    @Test func closingTheFocusedPanesActiveTabShowsItsNeighbourThere() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift", "c.swift", "d.swift"])
        try await fixture.tabs.moveToOtherPane(fixture.tab("d.swift").id)
        try await fixture.tabs.move(fixture.tab("c.swift").id, to: .secondary, atSlot: 0) // Right: c d, c active.
        await fixture.tabs.closeActive()
        #expect(fixture.active == "d.swift" && fixture.tabs.panes.focusedPane == .secondary)
        #expect(shown(fixture, .primary) == "b.swift", "the other pane is untouched")
    }

    @Test func closingTheLastTabOfTheFocusedPaneUnsplitsAndShowsTheOtherPanesTab() async throws {
        let fixture = await threeTabs()
        try await fixture.tabs.moveToOtherPane(fixture.tab("c.swift").id) // Right: c (focused). Left shows b.
        await fixture.tabs.closeActive()
        #expect(!fixture.tabs.isSplit)
        #expect(fixture.active == "b.swift")
        #expect(fixture.strip == ["a.swift", "b.swift"])
    }

    @Test func closingTheLastTabOfTheOtherPaneUnsplitsAndKeepsTheActiveTab() async throws {
        let fixture = await threeTabs()
        try await fixture.tabs.moveToOtherPane(fixture.tab("c.swift").id)
        try await fixture.tabs.activate(fixture.tab("a.swift").id) // Left focused, a active.
        try await fixture.tabs.close(fixture.tab("c.swift").id)
        #expect(!fixture.tabs.isSplit)
        #expect(fixture.active == "a.swift")
    }

    @Test func closeOthersAndToTheRightStayInTheChipsPane() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift", "c.swift", "d.swift"])
        try await fixture.tabs.moveToOtherPane(fixture.tab("d.swift").id)
        try await fixture.tabs.closeOthers(fixture.tab("b.swift").id)
        #expect(fixture.strip == ["b.swift", "d.swift"])
        #expect(fixture.tabs.isSplit)
        try await fixture.tabs.move(fixture.tab("b.swift").id, to: .secondary, atSlot: 0)
        #expect(!fixture.tabs.isSplit, "b was the left pane's last tab")
        await fixture.open(["e.swift"])
        try await fixture.tabs.moveToOtherPane(fixture.tab("e.swift").id) // Left: b d. Right: e.
        try await fixture.tabs.closeTabsToTheRight(fixture.tab("b.swift").id)
        #expect(fixture.strip == ["b.swift", "e.swift"], "d closed; e is in the other pane")
    }

    // MARK: The keyboard's pane

    @Test func focusingAPaneShowsItsTabWithTheKeyboard() async throws {
        let fixture = await threeTabs()
        try await fixture.tabs.moveToOtherPane(fixture.tab("c.swift").id)
        #expect(!fixture.tabs.canFocus(.secondary), "it has the keyboard")
        #expect(fixture.tabs.canFocus(.primary))
        await fixture.tabs.focus(.primary)
        #expect(fixture.active == "b.swift" && fixture.tabs.panes.focusedPane == .primary)
        #expect(shown(fixture, .secondary) == "c.swift")
        await fixture.tabs.focus(.secondary)
        #expect(fixture.active == "c.swift")
    }

    @Test func focusingDoesNothingUnsplit() async {
        let fixture = await threeTabs()
        #expect(!fixture.tabs.canFocus(.primary) && !fixture.tabs.canFocus(.secondary))
        await fixture.tabs.focus(.secondary)
        #expect(fixture.active == "c.swift")
    }

    @Test func theOtherPanesEditorTakingTheKeyboardFocusesItsPane() async throws {
        let fixture = await threeTabs()
        try await fixture.tabs.moveToOtherPane(fixture.tab("c.swift").id)
        let left = try fixture.tab("b.swift").id
        fixture.tabs.updateEditorFocus(tabID: left, isFocused: true)
        #expect(await Poll.until { fixture.tabs.panes.focusedPane == .primary })
        #expect(fixture.active == "b.swift")
    }

    @Test func nextAndPreviousTabCycleInTheFocusedPane() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift", "c.swift", "d.swift"])
        try await fixture.tabs.moveToOtherPane(fixture.tab("b.swift").id)
        try await fixture.tabs.move(fixture.tab("d.swift").id, to: .secondary, atSlot: 1) // Right: b d, d active.
        await fixture.tabs.selectNextTab()
        #expect(fixture.active == "b.swift")
        await fixture.tabs.selectNextTab()
        #expect(fixture.active == "d.swift")
        await fixture.tabs.selectPreviousTab()
        #expect(fixture.active == "b.swift")
    }

    // MARK: Opening

    @Test func aFileOpensInTheFocusedPane() async throws {
        let fixture = await threeTabs()
        try await fixture.tabs.moveToOtherPane(fixture.tab("c.swift").id)
        await fixture.open(["d.swift"])
        #expect(names(fixture, .secondary) == ["c.swift", "d.swift"])
        #expect(fixture.active == "d.swift")
    }

    @Test func aFileOpenInTheOtherPaneIsShownThereNotOpenedTwice() async throws {
        let fixture = await threeTabs()
        try await fixture.tabs.moveToOtherPane(fixture.tab("c.swift").id)
        await fixture.open(["a.swift"])
        #expect(fixture.strip.count == 3)
        #expect(fixture.active == "a.swift" && fixture.tabs.panes.focusedPane == .primary)
        #expect(shown(fixture, .secondary) == "c.swift")
    }

    @Test func eachPaneHasItsOwnPreviewTab() async throws {
        let fixture = Fixture()
        fixture.setUsesPreviewTab(true)
        await fixture.select(["a.swift"]) // Preview, left.
        await fixture.open(["b.swift"])
        try await fixture.tabs.moveToOtherPane(fixture.tab("b.swift").id)
        await fixture.select(["c.swift"]) // A preview in the right pane; the left one's stays.
        #expect(names(fixture, .primary) == ["a.swift"])
        #expect(names(fixture, .secondary) == ["b.swift", "c.swift"])
        await fixture.select(["d.swift"]) // Replaces the right pane's preview only.
        #expect(names(fixture, .secondary) == ["b.swift", "d.swift"])
        #expect(names(fixture, .primary) == ["a.swift"])
    }

    @Test func bothShownDiffTabsCountAsOnScreen() async throws {
        let fixture = await threeTabs()
        try await fixture.tabs.moveToOtherPane(fixture.tab("c.swift").id)
        #expect(try fixture.tabs.isVisible(fixture.tab("b.swift").id))
        #expect(try fixture.tabs.isVisible(fixture.tab("c.swift").id))
        #expect(try !fixture.tabs.isVisible(fixture.tab("a.swift").id))
    }
}

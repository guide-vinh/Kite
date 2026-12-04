import Foundation
@testable import Kite
import Testing

/// The editor split's pure model (SPLIT): panes per tab id, the focused pane and the other pane's shown tab, the
/// un-split when a pane empties, slots of a pane's strip in the whole order, and the divider's clamped width.
struct EditorPaneLayoutTests {
    private let a = UUID()
    private let b = UUID()
    private let c = UUID()
    private let d = UUID()

    private var order: [UUID] {
        [a, b, c, d]
    }

    @Test func everyTabStartsInThePrimaryPane() {
        let layout = EditorPaneLayout()
        #expect(!layout.isSplit)
        #expect(layout.pane(of: a) == .primary)
        #expect(layout.tabIDs(in: .primary, of: order) == order)
        #expect(layout.tabIDs(in: .secondary, of: order).isEmpty)
        #expect(layout.fraction == EditorPaneLayout.defaultFraction)
    }

    @Test func assigningATabSplitsAndEachPaneKeepsTheWholeOrder() {
        var layout = EditorPaneLayout()
        layout.assign(d, to: .secondary)
        layout.assign(b, to: .secondary)
        #expect(layout.isSplit)
        #expect(layout.tabIDs(in: .primary, of: order) == [a, c])
        #expect(layout.tabIDs(in: .secondary, of: order) == [b, d])
        layout.assign(b, to: .primary)
        #expect(layout.tabIDs(in: .secondary, of: order) == [d])
    }

    @Test func activatingATabOfTheOtherPaneMovesTheFocusAndKeepsThePreviousTabShown() {
        var layout = EditorPaneLayout()
        layout.assign(c, to: .secondary)
        layout.activated(c, previous: a)
        #expect(layout.focusedPane == .secondary)
        #expect(layout.otherActiveTabID == a)
        #expect(layout.activeTabID(in: .primary, focusedActive: c) == a)
        #expect(layout.activeTabID(in: .secondary, focusedActive: c) == c)
        #expect(layout.visibleTabIDs(focusedActive: c) == [a, c])
        layout.activated(a, previous: c) // Back: c stays shown in the secondary pane.
        #expect(layout.focusedPane == .primary)
        #expect(layout.otherActiveTabID == c)
    }

    @Test func activatingInTheSamePaneChangesNothingHere() {
        var layout = EditorPaneLayout()
        layout.assign(c, to: .secondary)
        layout.focus(.primary, otherActive: c)
        layout.activated(b, previous: a)
        #expect(layout.focusedPane == .primary)
        #expect(layout.otherActiveTabID == c)
    }

    @Test func unsplitActivationNeverMovesTheFocus() {
        var layout = EditorPaneLayout()
        layout.activated(b, previous: a)
        #expect(layout.focusedPane == .primary)
        #expect(layout.otherActiveTabID == nil)
    }

    @Test func anEmptiedSecondaryPaneUnsplits() {
        var layout = EditorPaneLayout()
        layout.assign(c, to: .secondary)
        layout.focus(.primary, otherActive: c)
        #expect(layout.normalize(order: [a, b]) == .secondary)
        #expect(!layout.isSplit)
        #expect(layout.otherActiveTabID == nil)
        #expect(layout.focusedPane == .primary)
    }

    @Test func anEmptiedPrimaryPaneUnsplitsWithEveryTabInThePrimaryPane() {
        var layout = EditorPaneLayout()
        layout.assign(c, to: .secondary)
        layout.assign(d, to: .secondary)
        layout.focus(.secondary, otherActive: a)
        #expect(layout.normalize(order: [c, d]) == .primary)
        #expect(!layout.isSplit)
        #expect(layout.pane(of: c) == .primary && layout.pane(of: d) == .primary)
        #expect(layout.focusedPane == .primary)
    }

    @Test func normalizeKeepsASplitWithTabsOnBothSidesAndForgetsClosedTabs() {
        var layout = EditorPaneLayout()
        layout.assign(c, to: .secondary)
        layout.assign(d, to: .secondary)
        layout.focus(.primary, otherActive: d)
        #expect(layout.normalize(order: [a, c]) == nil)
        #expect(layout.isSplit)
        #expect(layout.secondaryTabIDs == [c])
        #expect(layout.otherActiveTabID == nil, "the shown tab of the other pane was closed")
    }

    @Test func normalizeOfAnUnsplitAreaReportsNothing() {
        var layout = EditorPaneLayout()
        #expect(layout.normalize(order: order) == nil)
        #expect(layout.normalize(order: []) == nil)
    }

    @Test func aPaneSlotMapsToTheWholeOrder() {
        var layout = EditorPaneLayout()
        layout.assign(b, to: .secondary)
        layout.assign(d, to: .secondary) // Primary: a, c. Secondary: b, d.
        #expect(layout.orderIndex(forSlot: 0, in: .secondary, order: order, moving: nil) == 1, "before b")
        #expect(layout.orderIndex(forSlot: 1, in: .secondary, order: order, moving: nil) == 3, "before d")
        #expect(layout.orderIndex(forSlot: 2, in: .secondary, order: order, moving: nil) == 4, "after d")
        #expect(layout.orderIndex(forSlot: 1, in: .primary, order: order, moving: nil) == 2, "before c")
        #expect(layout.orderIndex(forSlot: Int.max, in: .primary, order: order, moving: nil) == 3, "after c")
        #expect(layout.orderIndex(forSlot: 1, in: .secondary, order: order, moving: a) == 2, "counted without a")
    }

    @Test func anEmptyPaneSlotIsTheStartOrTheEnd() {
        let layout = EditorPaneLayout()
        #expect(layout.orderIndex(forSlot: 0, in: .secondary, order: order, moving: nil) == 4)
        #expect(layout.orderIndex(forSlot: 3, in: .secondary, order: order, moving: b) == 3)
        #expect(EditorPaneLayout().orderIndex(forSlot: 0, in: .primary, order: [], moving: nil) == 0)
    }

    @Test func thePrimaryWidthKeepsBothPanesAtTheirMinimum() {
        var layout = EditorPaneLayout()
        #expect(layout.primaryWidth(in: 1000, minimumPaneWidth: 280) == 500)
        layout.fraction = 0.1
        #expect(layout.primaryWidth(in: 1000, minimumPaneWidth: 280) == 280)
        layout.fraction = 0.95
        #expect(layout.primaryWidth(in: 1000, minimumPaneWidth: 280) == 720)
        #expect(layout.primaryWidth(in: 500, minimumPaneWidth: 280) == 250, "too narrow for two: halves")
        #expect(layout.fraction == 0.95, "the stored place is kept for a wider window")
    }

    @Test func thePaneOnTheOtherSide() {
        #expect(EditorPane.primary.other == .secondary)
        #expect(EditorPane.secondary.other == .primary)
    }

    @Test func aFocusRequestReachesOnlyItsPane() {
        let request = EditorTerminalFocusRequest(count: 3, pane: .secondary)
        #expect(request.count(for: .secondary) == 3)
        #expect(request.count(for: .primary) == 0)
    }

    @Test func theFractionRecordIsKeptPerProjectNewestFirst() {
        let one = URL(filePath: "/p/one", directoryHint: .isDirectory)
        let two = URL(filePath: "/p/two", directoryHint: .isDirectory)
        var records = EditorPaneFractionRecord.storing(.init(project: one, fraction: 0.3), in: [], limit: 2)
        records = EditorPaneFractionRecord.storing(.init(project: two, fraction: 0.6), in: records, limit: 2)
        records = EditorPaneFractionRecord.storing(.init(project: one, fraction: 0.4), in: records, limit: 2)
        #expect(records.map(\.project) == [one, two])
        #expect(EditorPaneFractionRecord.fraction(for: one, in: records) == 0.4)
        let three = URL(filePath: "/p/three", directoryHint: .isDirectory)
        records = EditorPaneFractionRecord.storing(.init(project: three, fraction: 0.5), in: records, limit: 2)
        #expect(EditorPaneFractionRecord.fraction(for: two, in: records) == nil, "the oldest is dropped")
    }
}

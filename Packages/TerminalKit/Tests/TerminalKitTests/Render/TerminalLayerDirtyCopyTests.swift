import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// The layer's dirty-row copy (brief T17-mem): an update with no shift copies into its surface only the rows drawn
/// since that surface was last shown, then draws its own rows. Sequences of edits, scrolls, selection changes and
/// theme changes, with surfaces rotating two at a time, three at a time, or one held by the "window server" for
/// longer than the history: every cycle's layer equals a full redraw.
@MainActor
struct TerminalLayerDirtyCopyTests {
    /// How the surfaces rotate, through the view's `isLayerStoreInUse` seam.
    enum Rotation: CaseIterable {
        /// Nothing is in use: two surfaces alternate.
        case two
        /// The surface shown before the current one is still in use: three surfaces rotate.
        case three
        /// One spare stays in use for many updates, then is taken again (older than the history: copied in full).
        case heldLong
    }

    enum Step {
        case edit(row: Int)
        case scroll
        case selection
        case theme

        var isEdit: Bool {
            if case .edit = self {
                return true
            }
            return false
        }
    }

    /// The selection (rows 1–2, `toggleSelection`) is never edited while it is set: output on a selected line clears
    /// it, which redraws every row and would make `patchableEdits` wrong. Steps 2–4 touch only the bottom rows, so
    /// the surface held over steps 1–4 (`heldLong`) lacks rows only the forgotten steps 0–1 drew.
    static let steps: [Step] = [
        .edit(row: 1), .edit(row: 3), .edit(row: 5), .edit(row: 5), .edit(row: 5), .edit(row: 0), .scroll,
        .edit(row: 4), .edit(row: 0), .edit(row: 5), .selection, .edit(row: 4), .edit(row: 5), .theme, .edit(row: 3),
        .edit(row: 5), .scroll, .scroll, .edit(row: 1), .selection, .edit(row: 4), .edit(row: 0), .edit(row: 2),
        .edit(row: 3), .theme, .edit(row: 1), .edit(row: 5),
    ]
    /// Edits with stacked marks, wide CJK and a coloured background, so a stale row cannot match by chance.
    static let edits = ["Ữ", "中文", "\u{1B}[44mxy\u{1B}[0m", "ộ̣", "Ẫ"]
    /// The step before which the held spare is let go (`heldLong`): it is then older than the history
    /// (`maxLayerSurfaces` updates) and must be copied in full.
    static let heldSteps = 5

    @Test(arguments: RenderTestSupport.scales, Rotation.allCases)
    func everyCycleEqualsAFullRedraw(scale: CGFloat, rotation: Rotation) throws {
        let host = try RealCycleHost(
            columns: TerminalRealCycleShiftTests.columns, rows: TerminalRealCycleShiftTests.rows, scale: scale
        )
        defer { host.close() }
        let view = host.view
        view.isLayerStoreInUse = { store in
            rotation == .three && store === view.layerBacking.spares.last
        }
        TerminalRealCycleShiftTests.fill(host)
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0)
        var surfaces = Set<ObjectIdentifier>(), patched = 0
        for (index, step) in Self.steps.enumerated() {
            if rotation == .heldLong, index == 1 || index == Self.heldSteps {
                let held = index == 1 ? view.layerBacking.spares.first : nil
                view.isLayerStoreInUse = { [held] store in store === held }
            }
            try Self.apply(step, index: index, to: host)
            let comment: Comment = "step \(index) \(step) @\(scale)x \(rotation)"
            #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host, comment) == 0, comment)
            let store = try #require(view.layerBacking.store)
            surfaces.insert(ObjectIdentifier(store))
            patched += view.layerBacking.lastCopiedRows == nil ? 0 : 1
        }
        #expect(surfaces.count == (rotation == .two ? 2 : 3), "\(rotation) @\(scale)x")
        switch rotation {
        case .two: #expect(patched == Self.patchableEdits(depth: 1), "@\(scale)x")
        case .three: #expect(patched == Self.patchableEdits(depth: 2), "@\(scale)x")
        case .heldLong: #expect(patched > 0, "@\(scale)x")
        }
    }

    /// The edits whose surface can be patched: the `depth` steps before them (the updates since that surface was
    /// shown) were edits too, not a scroll, a selection or a theme change (each of which redraws or moves every row).
    static func patchableEdits(depth: Int) -> Int {
        steps.indices.count { index in
            index >= depth && (index - depth ... index).allSatisfy { steps[$0].isEdit }
        }
    }

    /// Two edits of different rows, then one more update: with two surfaces it copies exactly the row the
    /// previous update drew (the surface already holds everything else).
    @Test func anEditCopiesOnlyTheRowsTheOtherSurfaceLacks() throws {
        let host = try RealCycleHost(
            columns: TerminalRealCycleShiftTests.columns, rows: TerminalRealCycleShiftTests.rows, scale: 2
        )
        defer { host.close() }
        host.view.isLayerStoreInUse = { _ in false }
        TerminalRealCycleShiftTests.fill(host)
        host.displayCycle()
        try Self.apply(.edit(row: 1), index: 0, to: host)
        host.displayCycle()
        try Self.apply(.edit(row: 1), index: 1, to: host)
        host.displayCycle()
        let previous = host.view.lastRedrawnRows
        #expect(previous.contains(1) && previous.count < TerminalRealCycleShiftTests.rows)
        try Self.apply(.edit(row: 4), index: 2, to: host)
        #expect(try TerminalRealCycleShiftTests.cycleThroughTheLayer(host) == 0)
        #expect(host.view.layerBacking.lastCopiedRows == previous, "exactly the rows the previous update drew")
        #expect(host.view.lastRedrawnRows.contains(4))
    }

    static func apply(_ step: Step, index: Int, to host: RealCycleHost) throws {
        switch step {
        case let .edit(row):
            host.feed("\u{1B}7\u{1B}[\(row + 1);\(index % 8 + 1)H\(edits[index % edits.count])\u{1B}8")
        case .scroll:
            host.feed("\r\n" + TerminalScrollShiftPixelTests.line(60 + index))
        case .selection:
            try toggleSelection(host)
        case .theme:
            let variant: KiteSkyTheme.Variant = index.isMultiple(of: 2) ? .dark : .light
            try host.view.apply(theme: KiteSkyTheme.theme(variant))
        }
    }

    /// Selects rows 2–3 (columns 2–5), or clears the selection when there is one.
    static func toggleSelection(_ host: RealCycleHost) throws {
        guard host.view.selection == nil else {
            host.view.setSelection(nil)
            return
        }
        let reader = host.engine.reader()
        let first = reader.screenFirstLine
        var selection = TerminalSelection.begin(
            at: TerminalTextPosition(line: first + 1, column: 2), granularity: .character, rectangular: false,
            in: reader
        )
        selection.extend(to: TerminalTextPosition(line: first + 2, column: 5), in: reader)
        host.view.setSelection(selection)
    }
}

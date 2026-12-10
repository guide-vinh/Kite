import Foundation

/// The editor area's split (SPLIT, ADR 2026-12-04 editor-split-panes): which tabs are in the secondary pane, which pane
/// has the keyboard, the other pane's active tab and the divider's place. Pure, over tab ids; the tabs' one order
/// stays in `EditorTabsViewModel.tabs` (each pane's strip shows its own tabs in that order), and the focused pane's
/// active tab is `EditorTabsViewModel.activeTabID`, so every caller of "the active tab" keeps its meaning.
///
/// At most two panes. A pane never stays empty: once one has no tab left, the area un-splits (`normalize(order:)`)
/// and every tab is in `primary`.
struct EditorPaneLayout: Sendable, Equatable {
    /// The primary pane's share of the area's width when nothing is remembered.
    static let defaultFraction = 0.5

    /// The tabs in the secondary pane; every other tab is in the primary pane.
    private(set) var secondaryTabIDs: Set<UUID> = []
    /// The pane whose active tab is `EditorTabsViewModel.activeTabID` (the keyboard's pane).
    private(set) var focusedPane = EditorPane.primary
    /// The active tab of the pane that is not focused; `nil` unsplit, or while that pane shows no tab.
    private(set) var otherActiveTabID: UUID?
    /// The primary pane's share of the width (0…1); clamped for drawing by `primaryWidth(in:minimumPaneWidth:)`.
    var fraction = Self.defaultFraction

    /// Whether the area shows two panes.
    var isSplit: Bool {
        !secondaryTabIDs.isEmpty
    }

    /// The pane holding tab `id` (`primary` for a tab it does not know).
    func pane(of id: UUID) -> EditorPane {
        secondaryTabIDs.contains(id) ? .secondary : .primary
    }

    /// The ids of `order` that are in `pane`, in that order.
    func tabIDs(in pane: EditorPane, of order: [UUID]) -> [UUID] {
        order.filter { self.pane(of: $0) == pane }
    }

    /// The tab `pane` shows: `focusedActive` (the view model's active tab) for the focused pane, else the other one.
    func activeTabID(in pane: EditorPane, focusedActive: UUID?) -> UUID? {
        pane == focusedPane ? focusedActive : otherActiveTabID
    }

    /// The tabs on screen: each pane's active tab.
    func visibleTabIDs(focusedActive: UUID?) -> Set<UUID> {
        Set([focusedActive, otherActiveTabID].compactMap(\.self))
    }

    /// The focused pane's active tab changed from `previous` to `active`. A tab of the other pane moves the keyboard
    /// there; the pane it leaves keeps `previous` on screen.
    mutating func activated(_ active: UUID?, previous: UUID?) {
        guard let active, isSplit, pane(of: active) != focusedPane else {
            return
        }
        otherActiveTabID = previous.flatMap { pane(of: $0) == focusedPane ? $0 : nil }
        focusedPane = pane(of: active)
    }

    /// Puts tab `id` in `pane` (a new tab in the focused pane, a move, the restore).
    mutating func assign(_ id: UUID, to pane: EditorPane) {
        switch pane {
        case .primary:
            secondaryTabIDs.remove(id)
        case .secondary:
            secondaryTabIDs.insert(id)
        }
    }

    /// Sets the unfocused pane's active tab (`nil`: it shows none).
    mutating func setOtherActive(_ id: UUID?) {
        otherActiveTabID = id
    }

    /// Gives the keyboard to `pane` with `otherActive` left on screen in the pane it leaves; the caller makes `pane`'s
    /// tab the active one.
    mutating func focus(_ pane: EditorPane, otherActive: UUID?) {
        focusedPane = pane
        otherActiveTabID = otherActive
    }

    /// Forgets the tabs that are no longer in `order` and un-splits when a split area has an empty pane. Returns the
    /// pane that emptied (the caller shows the other pane's tab when the emptied one had the keyboard), or `nil` when
    /// the
    /// area stays as it was (still split, or never split).
    @discardableResult
    mutating func normalize(order: [UUID]) -> EditorPane? {
        let wasSplit = isSplit
        let present = Set(order)
        secondaryTabIDs.formIntersection(present)
        if let other = otherActiveTabID, !present.contains(other) || pane(of: other) == focusedPane {
            otherActiveTabID = nil
        }
        guard wasSplit else {
            return nil
        }
        let emptied: EditorPane
        if secondaryTabIDs.isEmpty {
            emptied = .secondary
        } else if secondaryTabIDs.count == present.count {
            emptied = .primary
        } else {
            return nil
        }
        unsplit()
        return emptied
    }

    /// The index in the whole order where a tab dropped into `slot` (0…count) of `pane`'s strip goes; `moving` is left
    /// out of the count (it is taken out first). The end of a pane is after its last tab (or the whole order's end).
    func orderIndex(forSlot slot: Int, in pane: EditorPane, order: [UUID], moving: UUID?) -> Int {
        let rest = order.filter { $0 != moving }
        let members = rest.indices.filter { self.pane(of: rest[$0]) == pane }
        guard !members.isEmpty else {
            return pane == .primary ? 0 : rest.count
        }
        let clamped = min(max(slot, 0), members.count)
        return clamped < members.count ? members[clamped] : members[members.count - 1] + 1
    }

    /// The primary pane's width in an area `width` wide, both panes at least `minimumPaneWidth` (an area too narrow
    /// for that halves). The stored fraction is not changed, so a wider window gets it back.
    func primaryWidth(in width: Double, minimumPaneWidth: Double) -> Double {
        guard width >= 2 * minimumPaneWidth else {
            return width / 2
        }
        return min(max(width * fraction, minimumPaneWidth), width - minimumPaneWidth)
    }

    // MARK: Private

    private mutating func unsplit() {
        secondaryTabIDs = []
        focusedPane = .primary
        otherActiveTabID = nil
    }
}

import Foundation

/// Reopen Closed Tab for file tabs (REOPENTAB, ADR 2026-12-11-reopen-closed-tab). A tab the user closes (Close, Close
/// Others, Close Tabs to the Right; never a tab the strip drops by itself, a diff, a terminal or an image viewer) is
/// handed to `onClosedForReopen` just before it goes. Reopening opens its file again from the disk, in the same pane if
/// that pane still exists, at the same place in the strip, with its caret, selection and scroll; a terminal tab is the
/// terminal panel's (`TerminalTabsViewModel+Reopen`).
extension EditorTabsViewModel {
    /// Hands the file tabs among `closing` to `onClosedForReopen`, one entry each, in strip order.
    func noteClosedForReopen(_ closing: [EditorTab]) {
        guard let onClosedForReopen else {
            return
        }
        closing.compactMap(closedRecord(of:)).forEach { onClosedForReopen(.editor($0)) }
    }

    /// Brings `closed` back with the keyboard in it, at the end of the remaining pane when its own pane is gone. A tab
    /// of the same file that is open already is selected instead; a file that is gone is reported in the banner
    /// (`ReopenClosedTabError`) and nothing opens.
    func reopen(_ closed: ClosedEditorTab) async {
        if let open = tab(for: closed.url) {
            await selectFromStrip(open.id)
            return
        }
        guard await fileExists(closed.url) else {
            errors.report(ReopenClosedTabError.fileMissing(name: closed.url.lastPathComponent))
            return
        }
        let tab = reopenedTab(closed)
        let pane = existingPane(closed.place.pane)
        // A pane that is gone gave its tabs to the remaining one after its own: the tab goes at that pane's end.
        let slot = pane == closed.place.pane ? closed.place.slot : Int.max
        let index = panes.orderIndex(forSlot: slot, in: pane, order: tabs.map(\.id), moving: nil)
        insert(tab, atSlot: index, pane: pane)
        await selectFromStrip(tab.id)
        if let viewState = closed.viewState, self.tab(withID: tab.id) != nil {
            tab.editor.document?.buffer.requestViewState(viewState)
        }
        persist()
    }

    /// Where terminal `id`'s strip tab sits; `nil` when it has none (a panel terminal).
    func place(ofTerminal id: UUID) -> EditorStripPlace? {
        tab(forTerminal: id).map(place(of:))
    }

    /// `pane` while it exists; the focused pane once the area is no longer split.
    func existingPane(_ pane: EditorPane) -> EditorPane {
        pane == .secondary && !isSplit ? panes.focusedPane : pane
    }

    // MARK: Private

    private func place(of tab: EditorTab) -> EditorStripPlace {
        let pane = panes.pane(of: tab.id)
        return EditorStripPlace(pane: pane, slot: tabs(in: pane).firstIndex { $0.id == tab.id } ?? 0)
    }

    /// The entry of a file tab; `nil` for a diff, terminal or image viewer tab.
    private func closedRecord(of tab: EditorTab) -> ClosedEditorTab? {
        guard tab.isFile else {
            return nil
        }
        return ClosedEditorTab(
            url: tab.url,
            place: place(of: tab),
            viewState: tab.editor.document?.buffer.shownViewState,
            wrapsLines: tab.editor.softWrapOverride,
            showsMarkdownPreview: tab.markdownPreview != nil
        )
    }

    /// A permanent, unloaded tab for `closed` with its own view choices, as the launch restore makes them.
    private func reopenedTab(_ closed: ClosedEditorTab) -> EditorTab {
        let editor = makeEditor()
        editor.softWrapOverride = closed.wrapsLines
        let tab = EditorTab(url: closed.url, isPreview: false, editor: editor)
        if closed.showsMarkdownPreview, Self.namesMarkdown(closed.url) {
            showMarkdownPreview(in: tab)
        }
        return tab
    }
}

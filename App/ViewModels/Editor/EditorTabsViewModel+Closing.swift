import Foundation

/// Closing tabs, and the Save / Don't Save / Cancel questions for tabs with unsaved changes.
///
/// One dirty tab is asked about with the classic wording; several (Close Others, Close Tabs to the Right, the window
/// closing, quitting) are asked about ONCE with the files listed: Save All saves each in strip order and stops at the
/// first failure (shown in the banner). Clean tabs never ask. For Close Others / Close Tabs to the Right the clean
/// tabs are closed before the question, so Cancel keeps only the dirty ones (the clean ones are already gone, as in
/// VS Code). Close Others and Close Tabs to the Right leave terminal tabs open (`+Terminals`).
extension EditorTabsViewModel {
    /// The outcome of asking about tabs with unsaved changes.
    enum UnsavedResolution: Equatable {
        /// Saved (all of them) or Don't Save: closing may go on.
        case proceed
        /// Cancel: nothing closes.
        case cancelled
        /// A save failed (the banner shows it): the tabs not saved stay open.
        case saveFailed
    }

    /// Closes tab `id`; a dirty tab asks first. Returns whether it closed (Cancel or a failed save keeps it).
    @discardableResult
    func close(_ id: UUID) async -> Bool {
        guard let tab = tab(withID: id) else {
            return false
        }
        if let terminal = tab.terminal {
            return await onCloseTerminal?(terminal.id) ?? false // Its tab goes when the terminal closes.
        }
        if tab.isDirty {
            guard await resolveUnsaved([tab], reason: .closeTab) == .proceed else {
                return false
            }
        }
        guard self.tab(withID: id) != nil else {
            return false // Closed meanwhile (e.g. by another close while the question was open).
        }
        noteClosedForReopen([tab])
        await remove([tab])
        return true
    }

    /// ⌘W: closes the active tab. With `focusingNext`, the tab activated next takes the keyboard (⌘W from the editor);
    /// without it the keyboard stays where it is, so text typed next into the commit message cannot land in a file.
    @discardableResult
    func closeActive(focusingNext: Bool = true) async -> Bool {
        guard let activeTabID else {
            return false
        }
        let closed = await close(activeTabID)
        if closed, focusingNext {
            focusActiveEditor()
        }
        return closed
    }

    /// Close Others: every tab of `id`'s pane except `id` (SPLIT: the other pane keeps its tabs).
    func closeOthers(_ id: UUID) async {
        let pane = tabs(in: panes.pane(of: id))
        await closeGroup(pane.filter { $0.id != id && $0.terminal == nil })
    }

    /// Close Tabs to the Right: every tab after `id` in its pane.
    func closeTabsToTheRight(_ id: UUID) async {
        let pane = tabs(in: panes.pane(of: id))
        guard let index = pane.firstIndex(where: { $0.id == id }) else {
            return
        }
        await closeGroup(pane[(index + 1)...].filter { $0.terminal == nil })
    }

    /// The dirty tabs with their edit counts (`EditorBuffer.changeCount`). It changes when a tab becomes dirty or a
    /// dirty tab is edited again, so the quit flow can tell whether a window was edited after its question.
    var unsavedEdits: [UUID: Int] {
        Dictionary(uniqueKeysWithValues: tabs.filter(\.isDirty).map { tab in
            (tab.id, tab.editor.document?.buffer.changeCount ?? 0)
        })
    }

    /// The window is closing or the app quitting: asks once about every dirty tab. Returns whether closing may go
    /// on (no dirty tab, Don't Save, or every save succeeded).
    func confirmClosingAll(_ reason: UnsavedChangesPrompt.Reason) async -> Bool {
        let dirty = tabs.filter(\.isDirty)
        guard !dirty.isEmpty else {
            return true
        }
        return await resolveUnsaved(dirty, reason: reason) == .proceed
    }

    /// Asks one question about `dirty` and carries out the answer (Save saves each, stopping at the first failure).
    func resolveUnsaved(
        _ dirty: [EditorTab],
        reason: UnsavedChangesPrompt.Reason
    ) async -> UnsavedResolution {
        switch await prompter.ask(fileNames: dirty.map(\.fileName), reason: reason) {
        case .save:
            for tab in dirty where tab.isDirty {
                guard await tab.editor.save() else {
                    return .saveFailed
                }
            }
            return .proceed
        case .dontSave:
            return .proceed
        case .cancel:
            return .cancelled
        }
    }

    // MARK: Private

    private func closeGroup(_ group: [EditorTab]) async {
        await removeNotingForReopen(group.filter { !$0.isDirty })
        let dirty = group.filter(\.isDirty)
        guard !dirty.isEmpty else {
            return
        }
        let still = { [weak self] (tab: EditorTab) -> Bool in
            self?.tab(withID: tab.id) != nil
        }
        switch await resolveUnsaved(dirty, reason: .closeTab) {
        case .proceed:
            await removeNotingForReopen(dirty.filter(still))
        case .saveFailed:
            await removeNotingForReopen(dirty.filter { still($0) && !$0.isDirty }) // Saved before the failure.
        case .cancelled:
            break // Cancelled: nothing closes, so nothing is noted for Reopen Closed Tab.
        }
    }

    /// Notes `closing` for Reopen Closed Tab (each its own entry), then removes it.
    private func removeNotingForReopen(_ closing: [EditorTab]) async {
        noteClosedForReopen(closing)
        await remove(closing)
    }
}

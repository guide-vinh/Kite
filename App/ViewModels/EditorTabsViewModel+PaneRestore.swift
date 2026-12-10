import Foundation

/// Remembering the split per project (SPLIT): each file and diff tab's pane is in its record (`EditorTabRecord
/// .isInSecondaryPane`), each editor-area terminal's in the terminal's record, and the divider's place in
/// `AppSettings.editorPaneFractions`. The files and diffs come back first (`+Restore`), the terminals after them
/// (`WorkspaceViewModel+TerminalTabs`); a pane none of whose tabs came back (a session diff is never remembered, a
/// file may be gone, git may be unavailable, terminal restore may be off) leaves the area unsplit.
extension EditorTabsViewModel {
    /// Puts the restored file and diff tabs (the strip's tabs, in `entries`' order) in their remembered panes and the divider at
    /// its remembered place. Called before the remembered active tab is activated, which focuses its pane. When every
    /// restored file was in the secondary pane, they wait in the primary one for the terminals that filled
    /// the primary pane (`pendingSecondaryTabIDs`), so the area never shows an empty pane meanwhile.
    func restorePanes(ofFiles entries: [EditorTabRecord]) {
        restoreDividerFraction()
        let secondary = Set(zip(tabs, entries).compactMap { $1.isInSecondaryPane == true ? $0.id : nil })
        guard secondary.count < tabs.count else {
            pendingSecondaryTabIDs = secondary
            return
        }
        secondary.forEach { panes.assign($0, to: .secondary) }
    }

    /// Puts the restored editor-area terminals in their remembered panes: those in `secondary` in the secondary pane,
    /// the others in the primary one; then the pane without the keyboard shows a tab.
    func restorePanes(ofTerminals terminals: [TerminalTab], secondary: Set<UUID>) {
        for terminal in terminals {
            if let tab = tab(forTerminal: terminal.id) {
                panes.assign(tab.id, to: secondary.contains(terminal.id) ? .secondary : .primary)
            }
        }
        pendingSecondaryTabIDs.forEach { panes.assign($0, to: .secondary) }
        pendingSecondaryTabIDs = []
        panes.normalize(order: tabs.map(\.id))
        if let active = activeTabID, isSplit, panes.pane(of: active) != panes.focusedPane {
            panes.focus(panes.pane(of: active), otherActive: nil) // The active tab's pane has the keyboard.
        }
        showOtherPaneTab()
        rememberedOtherTabID = nil
        persist()
    }

    /// While split, the pane without the keyboard shows a tab when it shows none: the one it showed before the quit
    /// (`rememberedOtherTabID`, F3) while that tab is in it, else its first tab.
    func showOtherPaneTab() {
        guard isSplit, panes.otherActiveTabID == nil else {
            return
        }
        let other = panes.focusedPane.other
        let remembered = rememberedOtherTabID.flatMap { id in
            panes.pane(of: id) == other && tab(withID: id) != nil ? id : nil
        }
        panes.setOtherActive(remembered ?? tabs(in: other).first?.id)
    }

    /// Writes the divider's place for this project.
    func persistDividerFraction() {
        let record = EditorPaneFractionRecord(project: project, fraction: panes.fraction)
        let stored = settings.value(for: AppSettings.editorPaneFractions)
        settings.set(
            EditorPaneFractionRecord.storing(record, in: stored, limit: Limits.maxRememberedEditorTabProjects),
            for: AppSettings.editorPaneFractions
        )
    }

    // MARK: Private

    private func restoreDividerFraction() {
        if let fraction = EditorPaneFractionRecord.fraction(
            for: project, in: settings.value(for: AppSettings.editorPaneFractions)
        ) {
            panes.fraction = fraction
        }
    }
}

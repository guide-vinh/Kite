import CoreKit
import EditorKit
import Foundation

/// Diff tabs: opening one per file and side, and following a file between sides as the status changes (ADR 0039).
extension EditorTabsViewModel {
    func diffTab(for key: DiffTabKey) -> EditorTab? {
        tabs.first { $0.diff?.key == key }
    }

    /// Whether the active tab shows lines find can search.
    var activeDiffHasText: Bool {
        activeTab?.diff?.content.document != nil
    }

    /// Opens the diff of `key`: an open tab is activated (`.permanent` pins it); a new one replaces the clean preview
    /// tab or goes after the active tab. Nothing happens until git is available.
    func openDiff(_ key: DiffTabKey, url: URL, repository: URL, mode: OpenMode) async {
        if let existing = diffTab(for: key) {
            if mode == .permanent, existing.pin() {
                persist()
            }
            await activate(existing.id)
            return
        }
        guard let tab = makeDiffTab(key, url: url, repository: repository, isPreview: mode == .preview) else {
            return
        }
        insert(tab)
        await activate(tab.id)
    }

    /// A new, unloaded diff tab of `key` (it loads when first shown); `nil` until git is available.
    func makeDiffTab(_ key: DiffTabKey, url: URL, repository: URL, isPreview: Bool) -> EditorTab? {
        guard let diffService else {
            return nil
        }
        let loader = DiffTabLoader(diff: diffService, text: service, repository: repository)
        let model = DiffTabViewModel(key: key, url: url, loader: loader)
        model.onChip = { [weak self] action, path in
            self?.onDiffChip?(action, path)
        }
        model.onHunk = { [weak self] action, selection, fileName in
            self?.onDiffHunk?(action, selection, fileName)
        }
        return EditorTab(url: url, isPreview: isPreview, editor: makeEditor(), diff: model)
    }

    /// The status changed: every diff tab follows its file to the side that now has it, and refreshes.
    func gitStateChanged(_ state: GitPanelState) {
        guard case let .ready(presentation) = state else {
            return
        }
        for tab in tabs {
            guard let diff = tab.diff else { continue }
            let rows = presentation.sections.flatMap(\.rows).filter { $0.repositoryPath == diff.key.path }
            let available = Set(rows.map { DiffTabSide(section: $0.section) })
            if let side = diff.key.side.following(available: available), side != diff.key.side {
                let row = rows.first { DiffTabSide(section: $0.section) == side }
                move(tab, to: side, originalPath: row?.originalRepositoryPath)
            }
            diff.requestRefresh()
        }
    }

    /// "This session" took a new snapshot of now: each session diff tab of that baseline compares against it.
    func sessionSnapshotChanged(baseline: GitTreeID, current: GitTreeID) {
        for tab in tabs {
            guard let diff = tab.diff, case let .session(trees) = diff.key.side, trees.baseline == baseline,
                  trees.current != current
            else { continue }
            diff.retarget(
                to: .session(SessionDiffTrees(baseline: baseline, current: current)),
                originalPath: diff.key.originalPath
            )
        }
    }

    /// One tab per file and side: when the side already has a tab, this one gives way to it.
    private func move(_ tab: EditorTab, to side: DiffTabSide, originalPath: GitRepositoryPath?) {
        guard let diff = tab.diff else {
            return
        }
        let target = DiffTabKey(path: diff.key.path, originalPath: originalPath, side: side)
        guard let existing = diffTab(for: target) else {
            diff.retarget(to: side, originalPath: originalPath)
            return
        }
        let wasActive = activeTabID == tab.id
        Task {
            await remove([tab])
            if wasActive {
                await activate(existing.id)
            }
        }
    }
}

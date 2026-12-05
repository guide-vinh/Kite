import CoreKit
import Foundation

/// "This session" (G2): the terminal's session baselines get the snapshot service, the session list opens its rows'
/// session diffs, and Review Session Changes (FR-GIT-25) shows the Changes tool window on "This session".
extension WorkspaceViewModel {
    /// Called once from `init`.
    func connectSessionChanges() {
        terminal.baselineHooks.snapshotter = { [weak self] in
            await self?.resolveGitServices()?.snapshot
        }
        sessionChanges.onOpenDiff = { [weak self] row, trees, root, pinned in
            self?.openSessionDiff(of: row, trees: trees, repository: root, pinned: pinned)
        }
        sessionChanges.onSnapshot = { [weak self] baseline, current in
            self?.editorTabs.sessionSnapshotChanged(baseline: baseline, current: current)
        }
        connectBaseChanges()
    }

    /// "Against <base>" (G5-C): shown while the filter says so, its rows open the same read-only diff tabs, and a base
    /// that went away falls back to "All changes".
    private func connectBaseChanges() {
        baseChanges.isShown = { [weak self] in
            self?.sessionChanges.filter == .base
        }
        baseChanges.onBaseGone = { [weak self] in
            self?.sessionChanges.baseGone()
        }
        baseChanges.onOpenDiff = { [weak self] row, trees, root, pinned in
            self?.openSessionDiff(of: row, trees: trees, repository: root, pinned: pinned)
        }
        baseChanges.onSnapshot = { [weak self] baseline, current in
            self?.editorTabs.sessionSnapshotChanged(baseline: baseline, current: current)
        }
        sessionChanges.onFilterChange = { [weak self] _ in
            self?.baseChanges.requestRefresh()
        }
    }

    /// Git > Review Session Changes: the Changes tool window with "This session" selected. The keyboard stays where it
    /// is (the terminal keeps it). Nothing without a target; the item is disabled then.
    func reviewSessionChanges() {
        guard sessionChanges.reviewSessionChanges() else {
            return
        }
        toolWindows.show(.changes)
    }

    /// A session row's diff (FR-GIT-24): baseline tree against the latest snapshot of now, read-only.
    @discardableResult
    func openSessionDiff(
        of row: GitChangeRow, trees: SessionDiffTrees, repository: URL, pinned: Bool
    ) -> Task<Void, Never> {
        reveal(.editorArea) // Nothing opens behind a maximized terminal; a maximized editor area stays (F12).
        let url = row.url(in: repository)
        let key = DiffTabKey(path: row.repositoryPath, originalPath: row.originalRepositoryPath, side: .session(trees))
        let pending = lastSelectTask
        let task = Task { [editorTabs] in
            await pending?.value
            await editorTabs.openDiff(key, url: url, repository: repository, mode: pinned ? .permanent : .preview)
            if pinned {
                editorTabs.focusActiveEditor()
            }
        }
        lastSelectTask = task
        return task
    }
}

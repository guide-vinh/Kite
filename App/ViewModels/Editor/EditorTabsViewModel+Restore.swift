import CoreKit
import Foundation

/// Remembering the tabs per project (`AppSettings.editorOpenTabs`) and restoring them when the project opens.
///
/// Restore checks each remembered file off the main actor (the text service's `fingerprint(of:)`), drops missing
/// files silently (a `.debug` log without the path), keeps at most `Limits.maxRestoredEditorTabs` tabs (the first in
/// strip order) and loads only the active tab; the others load on their first activation, so launch stays fast.
/// Diff tabs come back too (DIFFRESTORE), unloaded, in their place and pane; they wait for git, and without git they
/// are dropped. A diff tab is kept whether or not its file exists (a deletion has a diff).
extension EditorTabsViewModel {
    /// Restores the project's remembered tabs, once per workspace. Does nothing when tabs were opened meanwhile (the
    /// user's newer choice wins). A second call waits for the first run to end, so a file opened from the system right
    /// after (`FileOpenRouter`) lands after the remembered tabs instead of dropping them.
    func restore() async {
        if let restoreTask {
            await restoreTask.value
            return
        }
        let task = Task { await self.restoreOnce() }
        restoreTask = task
        await task.value
    }

    private func restoreOnce() async {
        guard let record = EditorTabsRecord.record(for: project, in: settings.value(for: AppSettings.editorOpenTabs))
        else {
            return
        }
        let kept = await restorableEntries(of: record)
        guard tabs.isEmpty else {
            logger.debug("Tabs were opened before the remembered tabs were checked; not restoring")
            return
        }
        restoreTabs(kept.map(\.entry))
        restorePanes(ofFiles: kept.map(\.entry))
        let activeOffset = record.activeIndex.map { active in
            kept.firstIndex { $0.offset == active } ?? 0
        }
        if let activeOffset, tabs.indices.contains(activeOffset) {
            await activate(tabs[activeOffset].id)
        }
        rememberedOtherTabID = record.otherActiveIndex.flatMap { other in
            kept.firstIndex { $0.offset == other }.map { tabs[$0].id }
        }
        showOtherPaneTab()
        _ = await panes.otherActiveTabID.flatMap(tab(withID:))?.load() // Its body is its file, not Get Info (F3).
        persist()
    }

    /// Writes the file and diff tabs (strip order, preview flags, soft wrap choices, panes, each pane's active tab) for
    /// this project.
    /// A session diff is not remembered (its trees belong to the session); with one active, the remembered tab used
    /// last is remembered as active.
    func persist() {
        let remembered = tabs.compactMap { tab in record(of: tab).map { (id: tab.id, entry: $0) } }
        let isRemembered = { (id: UUID) in remembered.contains { $0.id == id } }
        let keepsActive = activeTabID.map(isRemembered) ?? true
        let active = keepsActive ? activeTabID : activationOrder.first(where: isRemembered)
        let other = panes.otherActiveTabID
        let record = EditorTabsRecord(
            project: project, tabs: remembered.map(\.entry), activeIndex: remembered.firstIndex { $0.id == active },
            otherActiveIndex: other.flatMap { id in remembered.firstIndex { $0.id == id } }
        )
        let stored = settings.value(for: AppSettings.editorOpenTabs)
        settings.set(
            EditorTabsRecord.storing(record, in: stored, limit: Limits.maxRememberedEditorTabProjects),
            for: AppSettings.editorOpenTabs
        )
    }

    /// Whether `url` is a file that still exists (off the main actor, the text service's `fingerprint(of:)`).
    func fileExists(_ url: URL) async -> Bool {
        do throws(TextFileError) {
            return try await service.fingerprint(of: url) != nil
        } catch {
            // The file exists but could not be checked (e.g. no permission): keep the tab; loading it on activation
            // reports the error in the banner.
            return true
        }
    }

    // MARK: Private

    /// The record of `tab`: a file tab, or a diff tab other than a session diff; `nil` for any other tab.
    private func record(of tab: EditorTab) -> EditorTabRecord? {
        let pane = panes.pane(of: tab.id) == .secondary ? true : nil
        if let diff = tab.diff {
            return EditorDiffTabRecord(key: diff.key, repository: diff.repository).map {
                EditorTabRecord(url: tab.url, isPreview: tab.isPreview, isInSecondaryPane: pane, diff: $0)
            }
        }
        guard tab.isFile else {
            return nil
        }
        return EditorTabRecord(
            url: tab.url, isPreview: tab.isPreview, wrapsLines: tab.editor.softWrapOverride,
            showsMarkdownPreview: tab.markdownPreview == nil ? nil : true, isInSecondaryPane: pane
        )
    }

    /// The record's entries that can come back, with their original positions, at most the restore limit: files that
    /// still exist, and diff tabs once git is available (`resolveDiffService`).
    private func restorableEntries(of record: EditorTabsRecord) async -> [(offset: Int, entry: EditorTabRecord)] {
        if diffService == nil, record.tabs.contains(where: { $0.diff != nil }) {
            diffService = await resolveDiffService?()
        }
        var kept: [(offset: Int, entry: EditorTabRecord)] = []
        for (offset, entry) in record.tabs.enumerated() {
            guard kept.count < Limits.maxRestoredEditorTabs else {
                break
            }
            if entry.diff != nil {
                if diffService != nil {
                    kept.append((offset, entry))
                } else {
                    logger.debug("Dropped a remembered diff tab: git is not available")
                }
            } else if await fileExists(entry.url) {
                kept.append((offset, entry))
            } else {
                logger.debug("Dropped a remembered editor tab whose file is missing")
            }
        }
        return kept
    }


    /// Creates unloaded tabs for `entries`; only the first preview flag is kept (one preview tab per pane at most).
    /// `entries` hold diff tabs only while `diffService` is set (`restorableEntries`), so every entry makes a tab.
    private func restoreTabs(_ entries: [EditorTabRecord]) {
        var hasPreview = false
        let restored = entries.compactMap { entry in
            let isPreview = entry.isPreview && !hasPreview
            hasPreview = hasPreview || isPreview
            if let diff = entry.diff {
                return makeDiffTab(diff.key, url: entry.url, repository: diff.repository, isPreview: isPreview)
            }
            let editor = makeEditor()
            editor.softWrapOverride = entry.wrapsLines
            let tab = EditorTab(url: entry.url, isPreview: isPreview, editor: editor)
            if entry.showsMarkdownPreview == true, Self.namesMarkdown(entry.url) {
                showMarkdownPreview(in: tab)
            }
            return tab
        }
        restored.forEach(adopt)
        append(restored)
    }
}

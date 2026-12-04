import CoreKit
import Foundation

/// Remembering the tabs per project (`AppSettings.editorOpenTabs`) and restoring them when the project opens.
///
/// Restore checks each remembered file off the main actor (the text service's `fingerprint(of:)`), drops missing
/// files silently (a `.debug` log without the path), keeps at most `Limits.maxRestoredEditorTabs` tabs (the first in
/// strip order) and loads only the active tab; the others load on their first activation, so launch stays fast.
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
        let kept = await existingEntries(of: record)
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
        showOtherPaneTab()
        persist()
    }

    /// Writes the file tabs (strip order, preview flags, soft wrap choices, active tab) for this project. Diff tabs are
    /// not remembered (ADR 0039); with one active, the file tab used last is remembered as active.
    func persist() {
        let fileTabs = tabs.filter(\.isFile)
        let active = (activeTab.map(\.isFile) ?? true) ? activeTabID : activationOrder.first { id in
            fileTabs.contains { $0.id == id }
        }
        let record = EditorTabsRecord(
            project: project,
            tabs: fileTabs.map {
                EditorTabRecord(
                    url: $0.url, isPreview: $0.isPreview, wrapsLines: $0.editor.softWrapOverride,
                    showsMarkdownPreview: $0.markdownPreview == nil ? nil : true,
                    isInSecondaryPane: panes.pane(of: $0.id) == .secondary ? true : nil
                )
            },
            activeIndex: fileTabs.firstIndex { $0.id == active }
        )
        let stored = settings.value(for: AppSettings.editorOpenTabs)
        settings.set(
            EditorTabsRecord.storing(record, in: stored, limit: Limits.maxRememberedEditorTabProjects),
            for: AppSettings.editorOpenTabs
        )
    }

    // MARK: Private

    /// The record's entries whose files still exist, with their original positions, at most the restore limit.
    private func existingEntries(of record: EditorTabsRecord) async -> [(offset: Int, entry: EditorTabRecord)] {
        var kept: [(offset: Int, entry: EditorTabRecord)] = []
        for (offset, entry) in record.tabs.enumerated() {
            guard kept.count < Limits.maxRestoredEditorTabs else {
                break
            }
            if await fileExists(entry.url) {
                kept.append((offset, entry))
            } else {
                logger.debug("Dropped a remembered editor tab whose file is missing")
            }
        }
        return kept
    }

    private func fileExists(_ url: URL) async -> Bool {
        do throws(TextFileError) {
            return try await service.fingerprint(of: url) != nil
        } catch {
            // The file exists but could not be checked (e.g. no permission): keep the tab; loading it on activation
            // reports the error in the banner.
            return true
        }
    }

    /// Creates unloaded tabs for `entries`; only the first preview flag is kept (one preview tab per pane at most).
    private func restoreTabs(_ entries: [EditorTabRecord]) {
        var hasPreview = false
        let restored = entries.map { entry in
            let isPreview = entry.isPreview && !hasPreview
            hasPreview = hasPreview || isPreview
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

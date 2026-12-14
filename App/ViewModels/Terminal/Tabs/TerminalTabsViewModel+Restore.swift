import CoreKit
import Foundation
import TerminalUI

/// Restore terminal tabs per project (FR-TERM-18): the tabs (strip order, custom names, the folder each shell was in,
/// the Claude Code session name Kite started in each (step 52), the panel or the editor area, the selected tab) are
/// written to `AppSettings.terminalOpenTabs` when a tab opens, closes, is renamed or selected, and when the project
/// closes or the app quits; when the project opens again they come back, each with a **fresh** login shell in its
/// folder. No command is run again (an AI-session tab comes back as a plain shell, still tagged with its session name:
/// Coordinator types its line there again, `+Coordinator`; a tab that ran an agent offers Resume, `+Resume`, G4, and
/// after an update relaunch resumes on its own, `+UpdateResume`); the
/// output the tab had comes back above the new prompt when Restore terminal output is on (`+Scrollback`, FR-TERM-25).
///
/// The folder is the shell's own (libproc), read off the main actor with
/// `TerminalTabsMemory.folderReadTimeout` after each change and, for close and quit, before the shells end
/// (`captureFolders()`); a read that fails or times out keeps the last known folder. A panel without a memory (tests,
/// renders) never reads or writes the setting; with Settings → General → Restore terminal tabs off, nothing is
/// restored and the project's record is removed.
extension TerminalTabsViewModel {
    typealias RememberedTerminalTabs = (
        tabs: [TerminalTab], records: [TerminalTabRecord], selectedIndex: Int, editorAreaActive: TerminalTab?
    )

    /// The first tabs once the environment is ready: the remembered ones if any (at most
    /// `Limits.maxRestoredTerminalTabs`, a missing folder falls back to the project root), else one tab in the root. A
    /// tab the user opened while the folders were checked wins (nothing is restored then). The saved output is read
    /// (and its files deleted) only once the restore goes ahead (fix round 2, N10): a skipped restore takes no file.
    func openFirstTabs() async {
        var restoredToEditorArea = false
        defer {
            hasSettledFirstTabs = true
            persistTabs()
            if !restoredToEditorArea {
                onFirstTabsSettledOutsideEditorArea?() // MAXRESTORE: else the workspace's strip restore reports.
            }
        }
        let launchKeyboardRule = rememberedLaunchKeyboard() // SPLITKEY: before this session writes the record.
        await removeOrphanedScrollback()
        let remembered = await rememberedTabs()
        guard tabs.isEmpty, !isClosed else {
            logger.debug("A terminal tab opened before the remembered tabs were checked; not restoring")
            return
        }
        if let remembered {
            await readSavedScrollback(into: remembered.tabs, from: remembered.records)
            openRestoredTabs(
                remembered.tabs, selectedIndex: remembered.selectedIndex, editorAreaActive: remembered.editorAreaActive,
                stripIndexes: Self.stripIndexes(of: remembered.tabs, records: remembered.records),
                secondaryPane: Self.secondaryPane(of: remembered.tabs, records: remembered.records),
                otherPaneShown: Self.otherPaneShown(of: remembered.tabs, records: remembered.records)
            )
            applyLaunchKeyboard(launchKeyboardRule)
            restoredToEditorArea = remembered.tabs.contains { restored in
                restored.isInEditorArea && tabs.contains { $0 === restored }
            }
            startUpdateResumes(restored: remembered.tabs) // AUTORESUME: after an update relaunch only.
        } else {
            openTab(workingDirectory: nil)
        }
    }

    /// Appends `restored` (named, each in its folder) in order, selects the one at `selectedIndex` and starts a fresh
    /// shell in each, as `openTab` does (`+Restore`); the editor area's ones go to its strip, `editorAreaActive` shown
    /// there, each at its remembered place among the files (`stripIndexes`), in its pane (`secondaryPane`: those in the
    /// secondary one, SPLIT), `otherPaneShown` shown again in the pane without the keyboard (PANERESTORE). Nothing
    /// while the environment is loading or after close.
    func openRestoredTabs(
        _ restored: [TerminalTab], selectedIndex: Int, editorAreaActive: TerminalTab? = nil,
        stripIndexes: [UUID: Int] = [:], secondaryPane: Set<UUID> = [], otherPaneShown: UUID? = nil
    ) {
        guard let environment, !isClosed, restored.indices.contains(selectedIndex) else {
            return
        }
        setTabOrder(tabs + restored)
        let selected = restored[selectedIndex]
        setPanelSelection(selected.isInEditorArea ? panelTabs.first?.id : selected.id)
        restored.forEach { launch(in: $0, environment: environment) }
        let upper = restored.filter(\.isInEditorArea)
        if !upper.isEmpty {
            onEditorAreaTabsAdded?(upper, .restored(
                active: editorAreaActive?.id, stripIndexes: stripIndexes, secondaryPane: secondaryPane,
                otherPaneShown: otherPaneShown
            ))
        }
    }

    /// Close and quit, while the shells still run: reads every shell's folder and saves their output (`+Scrollback`),
    /// then writes the tabs.
    func captureFolders() async {
        guard memory != nil, hasSettledFirstTabs, !isClosed else {
            return
        }
        folderRefresh?.cancel()
        await refreshFolders()
        await saveScrollback()
        persistTabs()
    }

    /// Writes the tabs now (names, order, selection and the last known folders), then reads the folders again and
    /// writes once more if that read is not overtaken by a newer change.
    func tabsDidChange() {
        guard memory != nil, hasSettledFirstTabs, !isClosed else {
            return
        }
        persistTabs()
        folderRefresh?.cancel()
        folderRefresh = Task { [weak self] in
            await self?.refreshFolders()
            guard !Task.isCancelled else {
                return
            }
            self?.persistTabs()
        }
    }

    /// Writes this project's record (removes it while Restore terminal tabs is off). Nothing before the first tabs
    /// opened, so a panel that never showed keeps what was remembered.
    func persistTabs() {
        guard let memory, hasSettledFirstTabs, !isClosed else {
            return
        }
        let isEnabled = memory.store.value(for: AppSettings.restoresTerminalTabs)
        let record = TerminalTabsRecord(
            project: projectRoot,
            tabs: isEnabled ? tabs.map { tab in
                Self.record(
                    of: tab, isEditorAreaActive: tab.id == editorAreaActiveTabID,
                    editorStripIndex: editorStripIndex(tab.id),
                    isInSecondaryPane: editorStripPane(tab.id) == .secondary,
                    isOtherPaneShown: tab.id == editorAreaOtherPaneTabID,
                    isAdoptedCoordinator: tab.id == adoptedCoordinatorTabID
                )
            } : [],
            selectedIndex: tabs.firstIndex { $0.id == selectedTabID },
            editorHadKeyboard: launchKeyboard.editorHasKeyboard()
        )
        let stored = memory.store.value(for: AppSettings.terminalOpenTabs)
        let updated = TerminalTabsRecord.storing(record, in: stored, limit: Limits.maxRememberedTerminalTabProjects)
        memory.store.set(updated, for: AppSettings.terminalOpenTabs)
        // Saved outputs no record points to any more (dropped by the cap, closed or restored tabs): deleted.
        removeSavedScrollback(
            TerminalTabsRecord.scrollbackIDs(in: stored).subtracting(TerminalTabsRecord.scrollbackIDs(in: updated))
        )
    }

    // MARK: Private

    private static func record(
        of tab: TerminalTab, isEditorAreaActive: Bool, editorStripIndex: Int?, isInSecondaryPane: Bool,
        isOtherPaneShown: Bool, isAdoptedCoordinator: Bool
    ) -> TerminalTabRecord {
        TerminalTabRecord(
            customName: tab.customName,
            folder: tab.lastKnownFolder ?? tab.workingDirectory,
            scrollbackID: tab.scrollbackID,
            claudeSessionName: tab.claudeSessionName,
            agent: tab.runningAgent ?? tab.resumeOffer, // G4: an offer not taken yet is offered again next time.
            isInEditorArea: tab.isInEditorArea,
            isEditorAreaActive: isEditorAreaActive,
            editorStripIndex: editorStripIndex,
            isInSecondaryPane: isInSecondaryPane,
            isEditorAreaOtherPaneShown: isOtherPaneShown,
            isAdoptedCoordinator: isAdoptedCoordinator
        )
    }

    /// Each restored editor-area terminal's remembered place in the editor strip (DRAGTABS).
    private static func stripIndexes(of tabs: [TerminalTab], records: [TerminalTabRecord]) -> [UUID: Int] {
        Dictionary(uniqueKeysWithValues: zip(tabs, records).compactMap { tab, record in
            guard tab.isInEditorArea, let index = record.editorStripIndex else {
                return nil
            }
            return (tab.id, index)
        })
    }

    /// The restored editor-area terminals that were in the secondary editor pane (SPLIT).
    private static func secondaryPane(of tabs: [TerminalTab], records: [TerminalTabRecord]) -> Set<UUID> {
        Set(zip(tabs, records).compactMap { tab, record in
            tab.isInEditorArea && record.isInSecondaryPane == true ? tab.id : nil
        })
    }

    /// The restored editor-area terminal the pane without the keyboard showed (PANERESTORE).
    private static func otherPaneShown(of tabs: [TerminalTab], records: [TerminalTabRecord]) -> UUID? {
        zip(tabs, records).first { tab, record in
            tab.isInEditorArea && record.isEditorAreaOtherPaneShown == true
        }?.0.id
    }

    /// Reads every running shell's folder at once; an answer replaces the tab's last known folder, a failure or a
    /// timeout keeps it.
    private func refreshFolders() async {
        guard let memory else {
            return
        }
        let reads = tabs.compactMap { tab -> (TerminalTab, Task<URL?, Never>)? in
            guard tab.isRunning, let session = tab.session else {
                return nil
            }
            return (tab, Task { await TerminalShellFolderRead.folder(of: session, timeout: memory.folderReadTimeout) })
        }
        for (tab, read) in reads {
            if let folder = await read.value {
                tab.lastKnownFolder = folder
            }
        }
    }

    /// The project's remembered tabs, named and in their folders (not started, no output read yet), their records,
    /// which one to select and which one was the editor area's active tab; `nil` when restoring is off or nothing
    /// usable is remembered.
    private func rememberedTabs() async -> RememberedTerminalTabs? {
        guard let memory, memory.store.value(for: AppSettings.restoresTerminalTabs),
              let record = TerminalTabsRecord.record(
                  for: projectRoot, in: memory.store.value(for: AppSettings.terminalOpenTabs)
              )
        else {
            return nil
        }
        guard TerminalTabsRecord.readableVersions.contains(record.version) else {
            logger.debug("Remembered terminal tabs have another format version; not restoring")
            return nil
        }
        var restored: [TerminalTab] = []
        let entries = Array(record.tabs.prefix(Limits.maxRestoredTerminalTabs))
        for entry in entries {
            let folder = await existingFolder(entry.folder, memory: memory)
            let tab = makeTab(workingDirectory: folder)
            tab.lastKnownFolder = folder
            tab.rename(to: entry.customName ?? "")
            tab.claudeSessionName = entry.claudeSessionName
            if entry.isAdoptedCoordinator == true {
                adoptedCoordinatorTabID = tab.id
            }
            tab.resumeOffer = entry.agent // G4: offered, never started (`+Resume`).
            tab.isInEditorArea = entry.isInEditorArea == true || showsTerminalsAsTabs // TERMTAB: back where it was.
            restored.append(tab)
        }
        guard !restored.isEmpty else {
            return nil
        }
        let selected = record.selectedIndex.flatMap { restored.indices.contains($0) ? $0 : nil } ?? 0
        let active = zip(restored, entries).first { $0.1.isEditorAreaActive == true && $0.0.isInEditorArea }?.0
        // As editor tabs (`+LayoutMode`): a panel-era selection (its tab was in the panel when written) becomes the
        // strip's active terminal. One already in the editor area is not: no terminal was active there, so a file or
        // diff tab had the keyboard and keeps it, in its pane (PANERESTORE, run 48717331244 h11).
        let isPanelEra = entries[selected].isInEditorArea != true
        let shown = active ?? (showsTerminalsAsTabs && isPanelEra ? restored[selected] : nil)
        return (restored, entries, selected, shown)
    }

    /// `folder` if it is still a folder; `nil` (the project root) otherwise, logged without the path.
    private func existingFolder(_ folder: URL?, memory: TerminalTabsMemory) async -> URL? {
        guard let folder else {
            return nil
        }
        guard await memory.folderExists(folder) else {
            logger.debug("A remembered terminal folder is missing; the tab opens in the project root")
            return nil
        }
        return folder
    }
}

import CoreKit
import Foundation

/// Restore terminal output (FR-TERM-25, extends FR-TERM-18 `+Restore`): at project close and app quit, while the
/// shells still run, each tab's output (plain text, `Limits.maxRestoredScrollbackLines` /
/// `Limits.maxRestoredScrollbackBytes`, the newest lines) is saved to its own file and the file's id goes into the
/// tab's record; when the tab is restored the file is read into the new session's configuration and deleted.
///
/// Saved only while both Restore terminal tabs and Restore terminal output are on. Turning output off stops saving and
/// deletes nothing (Supervisor decision 7.2): a file goes when it is read, when its tab is closed, when its record is
/// dropped (project cap, or the project's tabs no longer remembered), or at launch when no record points to it.
extension TerminalTabsViewModel {
    /// Saves every running tab's output (close and quit, before the shells end). Each tab keeps its file id; a tab
    /// whose output is empty now has its older file deleted. Failures are logged; the tab then has no saved output.
    func saveScrollback() async {
        guard let store = memory?.scrollback, isSavingScrollback else {
            return
        }
        for tab in tabs where tab.isRunning {
            guard let session = tab.session else {
                continue
            }
            let text = await session.scrollbackText(
                maxLines: Limits.maxRestoredScrollbackLines, maxBytes: Limits.maxRestoredScrollbackBytes
            )
            await save(text, of: tab, in: store)
        }
    }

    /// Reads the saved output of each remembered tab into it (shown once its shell starts) and deletes the files. A
    /// tab whose file is missing or unreadable comes back without output (logged).
    func readSavedScrollback(into restored: [TerminalTab], from records: [TerminalTabRecord]) async {
        guard let store = memory?.scrollback else {
            return
        }
        for (tab, record) in zip(restored, records) {
            guard let id = record.scrollbackID else {
                continue
            }
            do {
                tab.restoredScrollback = try await store.take(id: id)
            } catch {
                // process-language: the log only
                let reason = error.localizedDescription
                logger.error("A terminal tab comes back without its output: \(reason, privacy: .public)")
            }
        }
    }

    /// Deletes, once per app run, the saved outputs no remembered tab points to (after the records loaded).
    func removeOrphanedScrollback() async {
        guard let memory, let store = memory.scrollback else {
            return
        }
        let referenced = TerminalTabsRecord.scrollbackIDs(in: memory.store.value(for: AppSettings.terminalOpenTabs))
        do {
            try await store.removeOrphans(keeping: referenced)
        } catch {
            logger.error("Old terminal output was not cleaned up: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// The user closed `tab`: its saved output (if any) is deleted.
    func forgetSavedScrollback(of tab: TerminalTab) {
        guard let id = tab.scrollbackID else {
            return
        }
        tab.scrollbackID = nil
        removeSavedScrollback([id])
    }

    /// Deletes the files of `ids` in the background (records no longer point to them); failures are logged.
    func removeSavedScrollback(_ ids: Set<UUID>) {
        guard !ids.isEmpty, let store = memory?.scrollback else {
            return
        }
        let logger = logger
        Task {
            do {
                try await store.remove(ids: ids)
            } catch {
                logger.error("Saved terminal output was not deleted: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    // MARK: Private

    /// Both switches on (Restore terminal tabs, Restore terminal output).
    private var isSavingScrollback: Bool {
        guard let store = memory?.store else {
            return false
        }
        return store.value(for: AppSettings.restoresTerminalTabs)
            && store.value(for: AppSettings.terminalRestoresScrollback)
    }

    private func save(_ text: String, of tab: TerminalTab, in store: any TerminalScrollbackStoring) async {
        guard !text.isEmpty else {
            forgetSavedScrollback(of: tab)
            return
        }
        let id = tab.scrollbackID ?? UUID()
        do {
            try await store.save(text, id: id)
            tab.scrollbackID = id
        } catch {
            logger.error("A terminal tab's output was not saved: \(error.localizedDescription, privacy: .public)")
        }
    }
}

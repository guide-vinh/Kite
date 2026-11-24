import CoreKit
import Foundation
import os

/// The command history on disk (brief 49 Peer 2, FR-TERM-20): one JSON file per project in the folder it is given
/// (the App passes `Application Support/<bundle id>/CommandHistory/`), named by the SHA-256 of the project's
/// canonical path, which the file also holds and which is checked on read (a file holding another path is not used).
///
/// Commands are kept by `CommandHistoryList`'s rules, at most `TerminalKitLimits.maxCommandHistoryEntries` per
/// project and `maxCommandHistoryProjects` files (the least recently written go). A recorded command is written
/// `TerminalKitTiming.commandHistoryWriteDebounce` later, so a burst is one write; `flush()` writes at once. Files are
/// written atomically, 0600 in a 0700 folder. A file that cannot be read makes `entries` throw
/// `CommandHistoryError.unreadable` and is never overwritten (recording into it does nothing) until `clear`. Never logs
/// command text or paths.
public actor FileCommandHistoryStore: CommandHistoryStore {
    /// One project's history as this store knows it.
    private enum History {
        case loaded([CommandHistoryEntry])
        case unreadable
    }

    private let disk: CommandHistoryDisk
    private let logger: Logger
    private let writeDebounce: Duration
    private let maxEntries: Int
    private let maxProjects: Int
    private let maxCommandBytes: Int
    /// Read or recorded histories by canonical path.
    private var histories: [String: History] = [:]
    /// The canonical paths whose history is not saved yet.
    private var unsaved: Set<String> = []
    private var pendingWrite: Task<Void, Never>?
    /// How many history files were written (tests check the debounce with it).
    private(set) var fileWriteCount = 0

    public init(folder: URL, loggerFactory: LoggerFactory) {
        self.init(folder: folder, logger: loggerFactory.logger(for: .terminalKit))
    }

    init(
        folder: URL,
        logger: Logger,
        writeDebounce: Duration = TerminalKitTiming.commandHistoryWriteDebounce,
        maxEntries: Int = TerminalKitLimits.maxCommandHistoryEntries,
        maxProjects: Int = TerminalKitLimits.maxCommandHistoryProjects,
        maxCommandBytes: Int = TerminalKitLimits.maxCommandHistoryCommandBytes
    ) {
        disk = CommandHistoryDisk(folder: folder)
        self.logger = logger
        self.writeDebounce = writeDebounce
        self.maxEntries = maxEntries
        self.maxProjects = maxProjects
        self.maxCommandBytes = maxCommandBytes
    }

    public func entries(project: URL) async throws -> [CommandHistoryEntry] {
        switch history(of: CommandHistoryFile.canonicalPath(of: project)) {
        case let .loaded(entries):
            entries
        case .unreadable:
            throw CommandHistoryError.unreadable
        }
    }

    public func record(_ command: ShellCommand, project: URL) async {
        guard CommandHistoryList.accepts(command.text, maxBytes: maxCommandBytes) else {
            return
        }
        let path = CommandHistoryFile.canonicalPath(of: project)
        guard case let .loaded(entries) = history(of: path) else {
            return // An unreadable history is kept as it is until the user clears it.
        }
        histories[path] = .loaded(CommandHistoryList.recording(command, into: entries, maxEntries: maxEntries))
        unsaved.insert(path)
        scheduleWrite()
    }

    public func remove(command: String, project: URL) async throws {
        let path = CommandHistoryFile.canonicalPath(of: project)
        guard case let .loaded(entries) = history(of: path) else {
            throw CommandHistoryError.unreadable
        }
        let remaining = entries.filter { $0.command != command }
        guard remaining.count != entries.count else {
            return
        }
        histories[path] = .loaded(remaining)
        unsaved.insert(path)
        guard save(path) else {
            throw CommandHistoryError.cannotWrite
        }
    }

    public func clear(project: URL) async throws {
        let path = CommandHistoryFile.canonicalPath(of: project)
        do {
            try disk.delete(CommandHistoryFile.fileName(forCanonicalPath: path))
        } catch {
            logger.error("Command history: a project's history file could not be deleted")
            throw CommandHistoryError.cannotDelete
        }
        histories[path] = .loaded([])
        unsaved.remove(path)
    }

    public func flush() async {
        pendingWrite?.cancel()
        pendingWrite = nil
        writeUnsaved()
    }

    // MARK: Private

    /// The project's history, read from its file the first time.
    private func history(of path: String) -> History {
        if let known = histories[path] {
            return known
        }
        let read: History = switch disk.read(CommandHistoryFile.fileName(forCanonicalPath: path)) {
        case .missing:
            .loaded([])
        case let .file(file):
            // Another project's file under this name (a renamed folder, a copied file): not used, and replaced by
            // this project's history at its first write.
            .loaded(file.project == path ? file.entries : [])
        case .unreadable:
            .unreadable
        }
        if case .unreadable = read {
            logger.error("Command history: a project's history file could not be read; it is kept as it is")
        }
        histories[path] = read
        return read
    }

    private func scheduleWrite() {
        guard pendingWrite == nil else {
            return
        }
        pendingWrite = Task { [writeDebounce] in
            // A cancelled wait means `flush()` wrote already; writing again then finds nothing unsaved.
            try? await Task.sleep(for: writeDebounce)
            guard !Task.isCancelled else {
                return
            }
            self.writeDebounced()
        }
    }

    private func writeDebounced() {
        pendingWrite = nil
        writeUnsaved()
    }

    private func writeUnsaved() {
        var written: Set<String> = []
        for path in unsaved where save(path) {
            written.insert(CommandHistoryFile.fileName(forCanonicalPath: path))
        }
        guard !written.isEmpty else {
            return
        }
        do {
            try disk.prune(toAtMost: maxProjects, keeping: written)
        } catch {
            logger.error("Command history: old project histories could not be removed")
        }
    }

    /// Writes the history of `path` now; `true` when it is saved. A failure is logged and the history stays unsaved,
    /// so the next write tries again.
    private func save(_ path: String) -> Bool {
        guard case let .loaded(entries) = histories[path] else {
            unsaved.remove(path)
            return false
        }
        do {
            try disk.write(
                CommandHistoryFile(project: path, entries: entries),
                as: CommandHistoryFile.fileName(forCanonicalPath: path)
            )
            fileWriteCount += 1
            unsaved.remove(path)
            return true
        } catch {
            logger.error("Command history: a project's history could not be saved")
            return false
        }
    }
}

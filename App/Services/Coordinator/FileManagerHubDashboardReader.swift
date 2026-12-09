import Foundation
import os

/// `HubDashboardFileReading` on the file system (HUBV2): one actor, so the reads never run on the main actor. A file
/// larger than `maxBytes` is not read (`HubFileProblem.tooLarge`); a file that is not UTF-8 is unreadable. Logs only
/// which kind of file failed, never a path's content.
actor FileManagerHubDashboardReader: HubDashboardFileReading {
    static let projectsFileName = "projects.md"
    static let ledgerFileName = "ledger.md"
    /// A project's status file, relative to its folder (written by its Supervisor).
    static let statusFilePath = "docs/slp/STATUS.md"

    private let home: URL
    private let maxBytes: Int
    private let maxProjects: Int
    private let calendarNow: @Sendable () -> Date
    private let logger: Logger

    init(
        home: URL, logger: Logger, maxBytes: Int = Limits.hubDashboardMaxFileBytes,
        maxProjects: Int = Limits.hubDashboardMaxProjects, now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.home = home
        self.logger = logger
        self.maxBytes = maxBytes
        self.maxProjects = maxProjects
        calendarNow = now
    }

    func read(hub: URL) -> HubDashboardSources {
        let projects = parse(file(hub.appending(path: Self.projectsFileName, directoryHint: .notDirectory))) {
            HubProjectsFile.parse($0, hub: hub, home: home)
        }
        let ledger = parse(file(hub.appending(path: Self.ledgerFileName, directoryHint: .notDirectory))) {
            HubLedgerFile.parse($0)
        }
        let entries = ((try? projects.get())?.entries ?? []).prefix(maxProjects) // A failure is shown from `projects`.
        var statuses: [String: HubStatusRead] = [:]
        for entry in entries {
            statuses[entry.name] = status(of: entry)
        }
        return HubDashboardSources(
            hub: hub, projects: projects, ledger: ledger, statuses: statuses, readAt: calendarNow()
        )
    }

    /// The folders worth watching for `sources`: the hub, and each listed project's `docs/slp/` that exists.
    func watchRoots(for sources: HubDashboardSources) -> [URL] {
        let folders = sources.entries.prefix(maxProjects).compactMap(\.folder).map {
            $0.appending(path: (Self.statusFilePath as NSString).deletingLastPathComponent, directoryHint: .isDirectory)
        }
        return [sources.hub] + folders.filter(isFolder)
    }

    private func status(of entry: HubProjectEntry) -> HubStatusRead {
        guard let folder = entry.folder else {
            return .problem(.noPath)
        }
        guard isFolder(folder) else {
            return .problem(.folderMissing)
        }
        switch file(folder.appending(path: Self.statusFilePath, directoryHint: .notDirectory)) {
        case let .text(text, modified): return .loaded(HubStatusFile.parse(text), modified: modified)
        case let .problem(problem): return .problem(problem)
        }
    }

    private func parse<Value>(_ read: HubFileRead, _ parse: (String) -> Value) -> Result<Value, HubFileFailure> {
        switch read {
        case let .text(text, _): .success(parse(text))
        case let .problem(problem): .failure(HubFileFailure(problem: problem))
        }
    }

    private func file(_ url: URL) -> HubFileRead {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]
        guard let values = try? url.resourceValues(forKeys: keys) else {
            return .problem(.missing) // No such file (or no access to its folder): shown as missing.
        }
        guard values.isRegularFile == true else {
            return .problem(.unreadable)
        }
        guard (values.fileSize ?? 0) <= maxBytes else {
            return .problem(.tooLarge)
        }
        do {
            let data = try Data(contentsOf: url)
            guard let text = String(data: data, encoding: .utf8) else {
                return .problem(.unreadable)
            }
            return .text(text, modified: values.contentModificationDate)
        } catch {
            logger.error("Coordinator dashboard: a file could not be read")
            return .problem(.unreadable)
        }
    }

    private func isFolder(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true // Unreadable: not a folder.
    }
}

import CoreKit
import Foundation
import os
@testable import TerminalKit

/// A temporary history folder and invented project folders for the command history tests (FR-TERM-20). Nothing
/// outside the temporary folder is read or written.
struct CommandHistoryStoreFixture {
    static let logger = Logger(subsystem: "kite.tests", category: "CommandHistory")
    /// Short enough that a test waits for it, long enough that a burst of records falls inside it.
    static let shortDebounce: Duration = .milliseconds(150)
    static let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    let root: URL
    let folder: URL
    let alpha: URL
    let beta: URL

    init() throws {
        // Made here, not with `TerminalTestSupport.makeTemporaryDirectory()`: that helper is main-actor isolated.
        root = FileManager.default.temporaryDirectory
            .appending(path: "CommandHistoryTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        folder = root.appending(path: "Support/CommandHistory", directoryHint: .isDirectory)
        alpha = root.appending(path: "projects/alpha", directoryHint: .isDirectory)
        beta = root.appending(path: "projects/beta", directoryHint: .isDirectory)
    }

    func makeStore(
        debounce: Duration = .zero,
        maxEntries: Int = TerminalKitLimits.maxCommandHistoryEntries,
        maxProjects: Int = TerminalKitLimits.maxCommandHistoryProjects
    ) -> FileCommandHistoryStore {
        FileCommandHistoryStore(
            folder: folder, logger: Self.logger, writeDebounce: debounce, maxEntries: maxEntries,
            maxProjects: maxProjects
        )
    }

    /// The history file of `project`.
    func file(of project: URL) -> URL {
        folder.appending(
            path: CommandHistoryFile.fileName(forCanonicalPath: CommandHistoryFile.canonicalPath(of: project)),
            directoryHint: .notDirectory
        )
    }

    func historyFiles() throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
    }

    func permissions(of url: URL) throws -> Int16? {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))
        return (attributes[.posixPermissions] as? NSNumber)?.int16Value
    }

    func remove() {
        try? FileManager.default.removeItem(at: root) // Test cleanup; a leftover temp folder is harmless.
    }

    /// A finished command `seconds` after `start`.
    static func command(_ text: String, at seconds: TimeInterval = 0, exit: Int32? = 0) -> ShellCommand {
        let date = start.addingTimeInterval(seconds)
        return ShellCommand(text: text, startedAt: date, finishedAt: exit == nil ? nil : date, exitStatus: exit)
    }
}

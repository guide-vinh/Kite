import Foundation
@testable import Kite
import os
import Testing

/// HUBV2: the reader on a temporary hub and projects: parsed files, a reason for every file it did not read (missing,
/// too large, not UTF-8, no folder), and the folders worth watching.
struct FileManagerHubDashboardReaderTests {
    private let root: URL
    private let hub: URL
    private let fileManager = FileManager.default

    init() throws {
        root = fileManager.temporaryDirectory.appending(
            path: "hubv2-reader-\(UUID().uuidString)",
            directoryHint: .isDirectory
        )
        hub = root.appending(path: "Kite Hub", directoryHint: .isDirectory)
        try fileManager.createDirectory(at: hub, withIntermediateDirectories: true)
    }

    private func reader(maxBytes: Int = Limits.hubDashboardMaxFileBytes) -> FileManagerHubDashboardReader {
        FileManagerHubDashboardReader(
            home: root, logger: Logger(subsystem: "kite.tests", category: "HubDashboardReader"), maxBytes: maxBytes
        )
    }

    private func write(_ text: String, to path: String, in folder: URL) throws {
        let url = folder.appending(path: path, directoryHint: .notDirectory)
        try fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    private func project(_ name: String) throws -> URL {
        let folder = root.appending(path: name, directoryHint: .isDirectory)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    @Test func readsTheHubAndEveryStatus() async throws {
        defer { try? fileManager.removeItem(at: root) } // Cleanup only; a leftover temp folder is harmless.
        let alpha = try project("alpha")
        _ = try project("beta")
        try write("state: running\ndoing: Port the parser", to: "docs/slp/STATUS.md", in: alpha)
        try write("""
        | project | session name | path |
        |---|---|---|
        | alpha | alpha | ~/alpha |
        | beta | beta | ../beta |
        | gamma | gamma | ~/gone |
        | delta | delta | |
        """, to: "projects.md", in: hub)
        let sources = await reader().read(hub: hub)
        #expect(sources.entries.map(\.name) == ["alpha", "beta", "gamma", "delta"])
        #expect(sources.statuses["alpha"]?.file?.doing == "Port the parser")
        #expect(sources.statuses["beta"] == .problem(.missing))
        #expect(sources.statuses["gamma"] == .problem(.folderMissing))
        #expect(sources.statuses["delta"] == .problem(.noPath))
        #expect(sources.ledger == .failure(HubFileFailure(problem: .missing)))
        let roots = await reader().watchRoots(for: sources)
        #expect(roots.map(\.lastPathComponent) == ["Kite Hub", "slp"])
    }

    @Test func aLargeOrBinaryFileIsNotRead() async throws {
        defer { try? fileManager.removeItem(at: root) } // Cleanup only; a leftover temp folder is harmless.
        try write(String(repeating: "x", count: 200), to: "projects.md", in: hub)
        try Data([0xFF, 0xFE, 0x00, 0xD8]).write(to: hub.appending(path: "ledger.md"))
        let sources = await reader(maxBytes: 100).read(hub: hub)
        #expect(sources.projects == .failure(HubFileFailure(problem: .tooLarge)))
        #expect(sources.ledger == .failure(HubFileFailure(problem: .unreadable)))
    }

    @Test func aMissingHubReadsAsMissingFiles() async {
        let sources = await reader().read(hub: root.appending(path: "nowhere", directoryHint: .isDirectory))
        #expect(sources.projects == .failure(HubFileFailure(problem: .missing)))
        #expect(sources.statuses.isEmpty)
    }
}

import Foundation

/// The committed session fixtures in `Tests/TerminalKitTests/Fixtures/sessions/`, located from this file's
/// `#filePath` (the directory is excluded from the target's resources in `Package.swift`).
enum SessionFixtures {
    static let recordingExtension = "termrec"
    /// Suffix of a sequence-inventory golden: `<name>.sequences.txt`.
    static let inventorySuffix = ".sequences.txt"
    /// Suffix written next to a golden when it does not match: `<name>.sequences.actual`.
    static let inventoryActualSuffix = ".sequences.actual"

    static var directory: URL {
        URL(filePath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appending(path: "Fixtures/sessions", directoryHint: .isDirectory)
    }

    /// The names (without extension) of every committed `.termrec`, sorted.
    static func recordingNames() -> [String] {
        // An unreadable directory gives no names; `SessionReplayTests` fails on an empty list, so this is not lost.
        let files = (try? FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false))) ?? []
        return files
            .filter { $0.hasSuffix(".\(recordingExtension)") }
            .map { String($0.dropLast(recordingExtension.count + 1)) }
            .sorted()
    }

    /// The names of every committed `<name>.sequences.txt`, sorted (file names with suffix).
    static func inventoryFileNames() -> [String] {
        // Same reasoning as `recordingNames()`.
        let files = (try? FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false))) ?? []
        return files.filter { $0.hasSuffix(inventorySuffix) }.sorted()
    }

    static func recordingURL(named name: String) -> URL {
        directory.appending(path: "\(name).\(recordingExtension)")
    }

    static func loadRecording(named name: String) throws -> TermRecording {
        try TermRecordingDecoder.decode(String(contentsOf: recordingURL(named: name), encoding: .utf8))
    }
}

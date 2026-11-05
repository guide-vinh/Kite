import Foundation
import Testing

/// Golden files of the screen replays in `Tests/TerminalKitTests/Fixtures/session-screens/<name>.txt`, with the
/// rules of TerminalCore's `ScreenGolden`: compared as UTF-8 bytes; on a mismatch (or a missing golden) the actual
/// text is written to `<name>.actual.txt` and the test fails; `KITE_UPDATE_SNAPSHOTS=1` rewrites the golden and still
/// fails, so an update never passes silently.
enum ScreenReplayGolden {
    private static let goldenExtension = "txt"
    private static let actualSuffix = ".actual"

    static var directory: URL {
        URL(filePath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appending(path: "Fixtures/session-screens", directoryHint: .isDirectory)
    }

    static func check(_ text: String, name: String, sourceLocation: SourceLocation = #_sourceLocation) {
        let actual = Data(text.utf8)
        let goldenURL = directory.appending(path: name).appendingPathExtension(goldenExtension)
        let actualURL = directory.appending(path: name + actualSuffix).appendingPathExtension(goldenExtension)
        if SessionRecordingSwitch.isSnapshotUpdateRequested {
            write(actual, to: goldenURL, sourceLocation: sourceLocation)
            Issue.record("\(name): golden rewritten; review it and run again", sourceLocation: sourceLocation)
            return
        }
        guard let golden = FileManager.default.contents(atPath: goldenURL.path(percentEncoded: false)) else {
            write(actual, to: actualURL, sourceLocation: sourceLocation)
            Issue.record("\(name): no golden; wrote \(actualURL.lastPathComponent)", sourceLocation: sourceLocation)
            return
        }
        guard golden == actual else {
            write(actual, to: actualURL, sourceLocation: sourceLocation)
            Issue.record(
                "\(name): differs from the golden; see \(actualURL.lastPathComponent)",
                sourceLocation: sourceLocation
            )
            return
        }
    }

    private static func write(_ data: Data, to url: URL, sourceLocation: SourceLocation) {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
        } catch {
            Issue.record("cannot write \(url.lastPathComponent): \(error)", sourceLocation: sourceLocation)
        }
    }
}

import Foundation
import Testing

/// Golden files for screen snapshots in `Tests/TerminalCoreTests/Fixtures/screen/<name>.txt`, compared as UTF-8
/// bytes (never `String ==`, which treats NFC and NFD as equal).
///
/// On a mismatch the actual snapshot is written to `<name>.actual.txt` and the test fails. With
/// `KITE_UPDATE_SNAPSHOTS=1` the golden is rewritten instead, and the test still fails so an update never passes
/// silently.
enum ScreenGolden {
    static let updateVariable = "KITE_UPDATE_SNAPSHOTS"
    private static let updateValue = "1"
    private static let goldenExtension = "txt"
    private static let actualSuffix = ".actual"

    /// `Tests/TerminalCoreTests/Fixtures/screen`, found from this file's path.
    static let directory = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("Fixtures")
        .appendingPathComponent("screen")

    static func check(_ snapshot: String, name: String, sourceLocation: SourceLocation = #_sourceLocation) {
        let actual = Data(snapshot.utf8)
        let goldenURL = directory.appendingPathComponent(name).appendingPathExtension(goldenExtension)
        let actualURL = directory.appendingPathComponent(name + actualSuffix).appendingPathExtension(goldenExtension)
        if ProcessInfo.processInfo.environment[updateVariable] == updateValue {
            write(actual, to: goldenURL, sourceLocation: sourceLocation)
            Issue.record(
                "\(name): golden rewritten (\(updateVariable)=1); review it and run again",
                sourceLocation: sourceLocation
            )
            return
        }
        guard let golden = FileManager.default.contents(atPath: goldenURL.path) else {
            write(actual, to: actualURL, sourceLocation: sourceLocation)
            Issue.record(
                "\(name): no golden at \(goldenURL.path); wrote \(actualURL.lastPathComponent)",
                sourceLocation: sourceLocation
            )
            return
        }
        guard golden == actual else {
            write(actual, to: actualURL, sourceLocation: sourceLocation)
            Issue.record(
                "\(name): snapshot differs from the golden; see \(actualURL.lastPathComponent)\n\(snapshot)",
                sourceLocation: sourceLocation
            )
            return
        }
    }

    private static func write(_ data: Data, to url: URL, sourceLocation: SourceLocation) {
        do {
            try data.write(to: url, options: .atomic)
        } catch {
            Issue.record("cannot write \(url.path): \(error)", sourceLocation: sourceLocation)
        }
    }
}

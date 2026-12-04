import Foundation

/// Snapshot-only sample for the terminal-first renders (brief 42, `max-*` and `read-*`): a prompt in the neutral
/// project "lumen-notes", a short status-like file listing and a few lines of a build log, as ANSI text. Fed into
/// real Kite terminal views by `SampleTerminalOutput.feedSample(_:)`. Invented names only, no path of this machine.
enum TerminalReadingSample {
    private static let esc = "\u{1B}["

    private static func sgr(_ code: String, _ text: String) -> String {
        "\(esc)\(code)m\(text)\(esc)0m"
    }

    private static func prompt(_ command: String) -> String {
        sgr("34", "~/Developer/lumen-notes") + " " + sgr("35", "main") + " " + sgr("36", "❯") + " " + command
    }

    private static var status: [String] {
        [
            prompt("git status --short"),
            sgr("32", " M") + " Sources/NoteIndex.swift",
            sgr("32", " M") + " Sources/NoteStore.swift",
            sgr("32", "A ") + " Sources/TagCloud.swift",
            sgr("31", "??") + " Tests/TagCloudTests.swift",
        ]
    }

    private static var build: [String] {
        [
            prompt("swift build"),
            sgr("2", "Building for debugging..."),
            sgr("2", "[1/6]") + " Compiling LumenNotes NoteIndex.swift",
            sgr("2", "[4/6]") + " Compiling LumenNotes TagCloud.swift",
            sgr("33", "warning:") + " 'legacyTitle' is deprecated: use 'title'",
            sgr("2", "[6/6]") + " Linking lumen-notes",
            sgr("32", "Build complete!") + sgr("2", " (4.82s)"),
            prompt(""),
        ]
    }

    /// The whole sample (13 lines: fits the 344 pt default panel at the default font size).
    static var text: String {
        (status + build).joined(separator: "\r\n")
    }
}

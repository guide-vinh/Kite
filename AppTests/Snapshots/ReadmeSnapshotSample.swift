import CoreKit
import Foundation

/// The fixed text of the public README's renders (brief RELREADME), for the invented project Quillnote of
/// `WebsiteSnapshotWindow`: agent tab titles, invented agent transcripts in the style of a terminal AI tool, and the
/// diff of `NoteStore.swift` that matches the window's three changes. Demo text only: no real transcript, person or
/// path. Served by fakes; never run.
enum ReadmeSnapshotSample {
    /// The agent tabs, in order: Claude Code (selected), Codex, Claude Code.
    static let tabTitles = ["Add note search", "Port the sync client", "Write the search tests"]
    static let claudeTabs = [0, 2]
    static let codexTab = 1
    static let changedPath = "Sources/NoteStore.swift"

    private static let reset = "\u{1B}[0m"
    private static let bullet = "\u{1B}[32m⏺\(reset) "
    private static let dim = "\u{1B}[2m"
    private static let bold = "\u{1B}[1m"
    private static let accent = "\u{1B}[35m"

    /// The selected tab after the agent finished: its tool calls and its summary.
    static var finishedText: String {
        lines([
            "\(bold)> add search to the notes list, newest first\(reset)",
            "",
            bullet + "I'll add a small search index and use it from NoteStore.",
            "",
            bullet + "\(bold)Write\(reset)(Sources/SearchIndex.swift)",
            "  \(dim)⎿  Wrote 42 lines to Sources/SearchIndex.swift\(reset)",
            "",
            bullet + "\(bold)Update\(reset)(Sources/NoteStore.swift)",
            "  \(dim)⎿  Updated Sources/NoteStore.swift with 11 additions\(reset)",
            "",
            bullet + "\(bold)Bash\(reset)(swift test)",
            "  \(dim)⎿  Test run with 18 tests passed after 0.41 seconds.\(reset)",
            "",
            bullet + "Search is in: NoteStore.search(_:) returns the matching notes, newest",
            "  first. 3 files changed, and the tests pass.",
            "",
            "\(accent)>\(reset) ",
        ])
    }

    /// The maximized terminal: the agent is still working and asks before it runs a command.
    static var askingText: String {
        lines([
            "\(bold)> where are the settings keys defined?\(reset)",
            "",
            bullet + "\(bold)Search\(reset)(pattern: \"SettingsKey\", path: \"Sources\")",
            "  \(dim)⎿  Found 4 files\(reset)",
            "",
            bullet + "They live in Sources/Settings/SettingsKeys.swift: one enum, 14 keys.",
            "  Three of them still use the old dotted names (note.sort, note.font,",
            "  sync.interval), and nothing migrates their stored values yet.",
            "",
            "\(bold)> rename the settings keys and migrate the old values\(reset)",
            "",
            bullet + "\(bold)Read\(reset)(Sources/Settings/SettingsKeys.swift)",
            "  \(dim)⎿  Read 64 lines\(reset)",
            "",
            bullet + "\(bold)Update\(reset)(Sources/Settings/SettingsKeys.swift)",
            "  \(dim)⎿  Updated Sources/Settings/SettingsKeys.swift with 12 additions and 9 removals\(reset)",
            "",
            bullet + "\(bold)Write\(reset)(Sources/Settings/SettingsMigration.swift)",
            "  \(dim)⎿  Wrote 38 lines to Sources/Settings/SettingsMigration.swift\(reset)",
            "",
            bullet + "The keys are renamed. Old values move over once, on the first launch.",
            "  Next I'll run the tests.",
            "",
            "  \(bold)Bash command\(reset)",
            "    swift test --filter SettingsMigrationTests",
            "",
            "  Do you want to run this command?",
            "  \(accent)❯ 1. Yes\(reset)",
            "    2. Yes, and don't ask again for swift test",
            "    3. No, and tell the agent what to do differently",
        ])
    }

    /// `NoteStore.swift`'s change: the search index and the search function.
    static let hunks: [GitDiffHunk] = [
        GitDiffHunk(oldStart: 5, oldCount: 7, newStart: 5, newCount: 8, heading: "", lines: [
            DiffSample.line(.context, "@MainActor", old: 5, new: 5),
            DiffSample.line(.context, "@Observable", old: 6, new: 6),
            DiffSample.line(.context, "final class NoteStore {", old: 7, new: 7),
            DiffSample.line(.context, "    private(set) var notes: [Note] = []", old: 8, new: 8),
            DiffSample.line(.addition, "    private let index = SearchIndex()", old: nil, new: 9),
            DiffSample.line(.context, "", old: 9, new: 10),
            DiffSample.line(.context, "    func add(_ note: Note) {", old: 10, new: 11),
            DiffSample.line(.context, "        notes.append(note)", old: 11, new: 12),
        ]),
        GitDiffHunk(oldStart: 12, oldCount: 6, newStart: 13, newCount: 16, heading: "final class NoteStore", lines: [
            DiffSample.line(.addition, "        index.insert(note)", old: nil, new: 13),
            DiffSample.line(.context, "    }", old: 12, new: 14),
            DiffSample.line(.context, "", old: 13, new: 15),
            DiffSample.line(.context, "    func remove(_ note: Note) {", old: 14, new: 16),
            DiffSample.line(.context, "        notes.removeAll { $0.id == note.id }", old: 15, new: 17),
            DiffSample.line(.addition, "        index.remove(note.id)", old: nil, new: 18),
            DiffSample.line(.context, "    }", old: 16, new: 19),
            DiffSample.line(.addition, "", old: nil, new: 20),
            DiffSample.line(
                .addition,
                "    /// Notes whose title or body contains `query`, newest first.",
                old: nil,
                new: 21
            ),
            DiffSample.line(.addition, "    func search(_ query: String) -> [Note] {", old: nil, new: 22),
            DiffSample.line(.addition, "        let ids = index.matches(for: query)", old: nil, new: 23),
            DiffSample.line(.addition, "        return notes", old: nil, new: 24),
            DiffSample.line(.addition, "            .filter { ids.contains($0.id) }", old: nil, new: 25),
            DiffSample.line(.addition, "            .sorted { $0.modified > $1.modified }", old: nil, new: 26),
            DiffSample.line(.addition, "    }", old: nil, new: 27),
            DiffSample.line(.context, "}", old: 17, new: 28),
        ]),
    ]

    /// The viewer's tab: the agent printed the paths of three screenshots it made.
    static let viewerText = lines([
        "\(bold)> render the note list in light and dark, and the empty state\(reset)",
        "",
        bullet + "Rendered 3 screenshots for review:",
        "  ⎿  renders/notes-light.png",
        "     renders/notes-dark.png",
        "     renders/notes-empty.png",
        "",
        bullet + "All three are 1280 × 800. Want me to tighten the row spacing?",
        "",
        "\(accent)>\(reset) ",
    ])
    static let viewerFiles = ["notes-light.png", "notes-dark.png", "notes-empty.png"]

    /// The Chat shot's terminal: the Claude Code session in the invented project Lumen that Chat shows beside it
    /// (`ChatSnapshotItems`, the clipped gauge).
    static let chatTerminalText = lines([
        "\(bold)> The gauge on the dashboard clips at the top.\(reset)",
        "\(bold)  Screenshot attached [Image #1]\(reset)",
        "",
        bullet + "The arc's stroke is centred on the frame edge,",
        "  so half the line falls outside. I'll inset it.",
        "",
        bullet + "\(bold)Read\(reset)(Sources/Widgets/GaugeView.swift)",
        "  \(dim)⎿  Read 92 lines\(reset)",
        "",
        bullet + "\(bold)Update\(reset)(Sources/Widgets/GaugeView.swift)",
        "  \(dim)⎿  Updated with 2 additions and 1 removal\(reset)",
        "",
        bullet + "\(bold)Bash\(reset)(swift test --filter GaugeTests)",
        "  \(dim)⎿  Test run with 14 tests passed\(reset)",
        "",
        bullet + "\(bold)Read\(reset)(renders/gauge-after.png)",
        "  \(dim)⎿  Read image (38KB)\(reset)",
        "",
        bullet + "Fixed. The arc now sits inside the frame at",
        "  every size.",
        "",
        bullet + "\(bold)Bash\(reset)(make lint)",
        "  \(dim)⎿  Running…\(reset)",
    ])

    /// The editor-area shot's tab titles: the hero's, the moved third tab's short enough for the editor strip.
    static let editorTabTitles = ["Add note search", "Port the sync client", "Search tests"]

    /// The terminal moved into the editor area (Search tests): the agent wrote the tests and ran them.
    static let editorTerminalText = lines([
        "\(bold)> write tests for NoteStore.search\(reset)",
        "",
        bullet + "\(bold)Read\(reset)(Sources/NoteStore.swift)",
        "  \(dim)⎿  Read 28 lines\(reset)",
        "",
        bullet + "\(bold)Write\(reset)(Tests/NoteSearchTests.swift)",
        "  \(dim)⎿  Wrote 56 lines to Tests/NoteSearchTests.swift\(reset)",
        "",
        bullet + "\(bold)Bash\(reset)(swift test --filter NoteSearchTests)",
        "  \(dim)⎿  ✔ Test matchesTitleAndBody() passed\(reset)",
        "     \(dim)✔ Test newestFirst() passed\(reset)",
        "     \(dim)✔ Test removedNoteIsNotFound() passed\(reset)",
        "     \(dim)✔ Test run with 6 tests passed after 0.12 seconds.\(reset)",
        "",
        bullet + "6 tests cover search: title and body matches, the",
        "  newest-first order, and notes removed from the store.",
        "",
        "\(accent)>\(reset) ",
    ])

    private static func lines(_ lines: [String]) -> String {
        lines.joined(separator: "\r\n")
    }
}

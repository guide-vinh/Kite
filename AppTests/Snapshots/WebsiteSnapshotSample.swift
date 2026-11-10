import Foundation

/// The website renders' fixed text (brief 41 C), for the invented project Quillnote: the Swift file open in the hero's
/// editor, the hero terminal's ordinary shell work, and the invented stand-in AI tool `aide`. Plain text only (no
/// SGR colours). Served by fakes; never compiled or run.
enum WebsiteSnapshotSample {
    /// The stand-in tool's command: invented, so the "Claude running" sparkle (lit only for `claude`) stays unlit.
    static let toolCommand = "aide"
    static let toolTabTitle = "aide — Quillnote"
    /// Ordinary shell tabs for the New AI Session strip and panel.
    static let shellTabTitles = ["zsh — Quillnote", "zsh — Sources", "zsh — Tests"]
    /// The hero terminal's tabs.
    static let heroTabTitles = ["zsh — Quillnote", "zsh — Tests"]

    private static let prompt = "quillnote % "

    static let swiftSource = """
    import Foundation
    import Observation

    /// Keeps the notes of one notebook and finds them by their words.
    @MainActor
    @Observable
    final class NoteStore {
        private(set) var notes: [Note] = []
        private let index = SearchIndex()

        func add(_ note: Note) {
            notes.append(note)
            index.insert(note)
        }

        func remove(_ note: Note) {
            notes.removeAll { $0.id == note.id }
            index.remove(note.id)
        }

        /// Notes whose title or body contains `query`, newest first.
        func search(_ query: String) -> [Note] {
            let ids = index.matches(for: query)
            return notes
                .filter { ids.contains($0.id) }
                .sorted { $0.modified > $1.modified }
        }
    }

    """

    /// `git status -sb`, `swift build` and `ls`, matching the hero's git status and tree.
    static var shellText: String {
        lines([
            prompt + "git status -sb",
            "## feature/note-search...origin/feature/note-search [ahead 1]",
            " M Package.swift",
            " M Sources/NoteStore.swift",
            "A  Sources/SearchIndex.swift",
            prompt + "swift build",
            "Building for debugging...",
            "[8/8] Compiling Quillnote SearchIndex.swift",
            "Build complete! (2.84s)",
            prompt + "ls",
            "Package.swift   README.md       Sources         Tests           docs",
            prompt,
        ])
    }

    /// The new tab after New AI Session typed the tool at the first prompt and the tool printed its banner.
    static var toolStartedText: String {
        lines([
            prompt + toolCommand,
            "aide 1.0 — ready. Type /help for commands.",
            "",
            "> ",
        ])
    }

    private static func lines(_ lines: [String]) -> String {
        lines.joined(separator: "\r\n")
    }
}

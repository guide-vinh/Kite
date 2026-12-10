/// What the editor area shows with nothing open (audit 0.1.10 D6): "No file open" with its file hints, or, while the
/// terminals are tabs in the editor area, the terminal empty state (New Terminal ⌘T, Show Terminals in Panel), since
/// the panel that would offer a new terminal is hidden.
enum EditorAreaEmptyState: Equatable {
    case noFile
    case noTerminal

    static func resolve(terminalsAsTabs: Bool) -> EditorAreaEmptyState {
        terminalsAsTabs ? .noTerminal : .noFile
    }
}

/// One status line of the rail's hover popover: its kind (which glyph and colour the view draws) and its text.
struct ProjectRailStatusLine: Sendable, Equatable, Identifiable {
    enum Kind: Sendable, Equatable {
        case changes
        case noChanges
        case terminalRunning
        case noTerminal
        case claudeRunning
        case bellRang
    }

    let kind: Kind
    let text: String

    var id: Kind {
        kind
    }
}

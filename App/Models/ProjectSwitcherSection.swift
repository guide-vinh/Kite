/// One headed group of the project quick switcher. Pure.
struct ProjectSwitcherSection: Sendable, Equatable, Identifiable {
    enum Kind: Sendable, Equatable {
        case open
        case recent
    }

    let kind: Kind
    let rows: [ProjectSwitcherRow]

    var id: Kind {
        kind
    }
}

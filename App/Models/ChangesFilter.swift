/// What the Changes panel lists (FR-GIT-23): the whole working tree, or what the AI session changed.
enum ChangesFilter: Sendable, Equatable, CaseIterable, Identifiable {
    case all
    case session

    var id: Self {
        self
    }
}

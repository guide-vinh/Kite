/// One non-empty section of the git panel.
struct GitChangeSection: Sendable, Equatable, Identifiable {
    let kind: GitSectionKind
    let rows: [GitChangeRow]

    var id: GitSectionKind {
        kind
    }
}

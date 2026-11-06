/// What the amend confirmation says (git spec §6, G04).
struct GitAmendCard: Sendable, Equatable {
    let title: String
    let message: String
}

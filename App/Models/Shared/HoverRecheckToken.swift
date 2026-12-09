/// What a strip or list hands its tabs or rows so they recheck their hover when it changes (UX1-08): a digest of the
/// items' identities in order. Closing, opening, moving or staging an item changes it; a title change does not.
struct HoverRecheckToken: Sendable, Equatable {
    /// Nothing to follow: the value outside a strip or list that sets one.
    static let none = HoverRecheckToken(digest: 0)

    private let digest: Int

    init(_ ids: some Sequence<some Hashable>) {
        var hasher = Hasher()
        for id in ids {
            hasher.combine(id)
        }
        digest = hasher.finalize()
    }

    private init(digest: Int) {
        self.digest = digest
    }
}

/// Options for `DirectoryListing.children(of:options:)`.
public struct ListingOptions: Sendable, Equatable {
    /// Include dotfiles and entries with the hidden file flag.
    public var includeHidden: Bool

    public init(includeHidden: Bool = false) {
        self.includeHidden = includeHidden
    }
}

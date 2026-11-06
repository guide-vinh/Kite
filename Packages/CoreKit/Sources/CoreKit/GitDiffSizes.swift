/// The sizes in bytes of the two sides of one diff; `nil` for a side that does not exist.
public struct GitDiffSizes: Sendable, Equatable {
    public var old: Int64?
    public var new: Int64?

    public init(old: Int64?, new: Int64?) {
        self.old = old
        self.new = new
    }
}

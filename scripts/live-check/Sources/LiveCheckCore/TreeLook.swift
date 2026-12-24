/// The result of looking for a row of the Files tree by name.
public enum TreeLook<Row> {
    case found(Row)
    /// Every row was seen with its name, and none is it.
    case absent
    /// Not found, and not every row was seen (`TreeSight.doubt`).
    case unknown(String)

    public init(notFound sight: TreeSight) {
        self = sight.doubt.map(TreeLook.unknown) ?? .absent
    }

    /// Whether the look proves what is wanted: the row there, or not there.
    public func proves(isThere wanted: Bool) -> Bool {
        switch self {
        case .found: wanted
        case .absent: !wanted
        case .unknown: false
        }
    }

    public var doubt: String? {
        if case let .unknown(reason) = self {
            reason
        } else {
            nil
        }
    }
}

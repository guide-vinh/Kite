/// When a new row came into the tree, from its number of rows: the time of the last change before the row was seen by
/// name.
/// Never earlier than the row's own arrival: a change noted after a search counts at the time it was noted.
public struct TreeArrival: Sendable, Equatable {
    private var count: Int
    public private(set) var lastChange: Duration?

    /// `count`: the rows before the command.
    public init(count: Int) {
        self.count = count
    }

    /// Notes the number of rows read at `time`; true when it is not the number noted before.
    public mutating func note(count: Int, at time: Duration) -> Bool {
        guard count != self.count else { return false }
        self.count = count
        lastChange = time
        return true
    }
}

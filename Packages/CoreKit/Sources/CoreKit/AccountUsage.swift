/// The usage limits of one AI tool's account. Either window can be unknown.
public struct AccountUsage: Sendable, Equatable {
    public var fiveHours: UsageWindow?
    public var week: UsageWindow?

    public init(fiveHours: UsageWindow? = nil, week: UsageWindow? = nil) {
        self.fiveHours = fiveHours
        self.week = week
    }

    public var isEmpty: Bool {
        fiveHours == nil && week == nil
    }

    /// Per window the newer report (several sessions report the same account).
    public func merged(with other: AccountUsage) -> AccountUsage {
        AccountUsage(
            fiveHours: UsageWindow.newest(fiveHours, other.fiveHours), week: UsageWindow.newest(week, other.week)
        )
    }
}

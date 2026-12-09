/// A percentage beside the menu bar icon, and whose it is.
///
/// Which ones show (`shown(of:)`): the highest 5-hour percentage of the tools. Near a weekly limit the week takes its
/// place, named as the week; with both near their limits, both show.
struct MenuBarUsageNumber: Sendable, Equatable {
    let tool: TerminalAgentKind
    let kind: MenuBarUsageWindow.Kind
    let percent: Int
    let isNearLimit: Bool
    let isStale: Bool

    static func shown(of accounts: [MenuBarUsageAccount]) -> [MenuBarUsageNumber] {
        let fiveHours = highest(.fiveHours, of: accounts)
        guard let week = highest(.week, of: accounts), week.isNearLimit else {
            return [fiveHours].compactMap(\.self)
        }
        return [fiveHours?.isNearLimit == true ? fiveHours : nil, week].compactMap(\.self)
    }

    /// The highest current percentage of `kind`; between equal ones a fresh value before an old one.
    private static func highest(_ kind: MenuBarUsageWindow.Kind, of accounts: [MenuBarUsageAccount])
        -> MenuBarUsageNumber?
    {
        let numbers = accounts.compactMap { account -> MenuBarUsageNumber? in
            guard let window = account.window(kind), let percent = window.percent else {
                return nil
            }
            return MenuBarUsageNumber(
                tool: account.tool, kind: kind, percent: percent, isNearLimit: window.isNearLimit,
                isStale: account.isStale
            )
        }
        return numbers.max { ($0.percent, $0.isStale ? 0 : 1) < ($1.percent, $1.isStale ? 0 : 1) }
    }
}

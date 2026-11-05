/// What Search Everywhere's field text asks for (pure): a leading `>` switches to the Actions tab (and is not part of
/// the query, as in VS Code's command palette); `name:N` or `name:N:C` searches files for `name` and goes to line `N`
/// (column `C`) of the chosen one (`LineColumnQuery`, as Go to Line).
struct SearchEverywhereQuery: Equatable, Sendable {
    private static let actionsPrefix: Character = ">"
    private static let lineSeparator: Character = ":"

    /// The text matched against names (the `>` and the `:N:C` suffix removed).
    let text: String
    /// The line (and column) to go to in the chosen file; `nil` without a `:N` suffix.
    let line: LineColumnQuery?
    /// The text started with `>`.
    let switchesToActions: Bool

    init(_ raw: String) {
        if raw.first == Self.actionsPrefix {
            text = String(raw.dropFirst())
            line = nil
            switchesToActions = true
            return
        }
        switchesToActions = false
        (text, line) = Self.splitLine(raw)
    }

    /// `raw` without its first `:` suffix that is a line (or line and column), and that line. A name containing `:`
    /// keeps the colons that do not start such a suffix.
    private static func splitLine(_ raw: String) -> (String, LineColumnQuery?) {
        var index = raw.startIndex
        while let colon = raw[index...].firstIndex(of: lineSeparator) {
            let suffix = raw[raw.index(after: colon)...]
            if let line = LineColumnQuery(String(suffix)) {
                return (String(raw[..<colon]), line)
            }
            index = raw.index(after: colon)
        }
        return (raw, nil)
    }
}

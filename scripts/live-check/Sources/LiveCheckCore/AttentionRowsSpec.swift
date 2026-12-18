import Foundation

/// ATTENTION (PLAN-021 track 3): the rows an `A3.script` step expects on the sessions board or the menu bar panel,
/// written `beta=Needs you; alpha=Working; gamma` (name, then `=` and the state's start; a name alone takes any
/// state), top to bottom. Pure.
public struct AttentionRowsSpec: Sendable, Equatable {
    public struct Entry: Sendable, Equatable {
        public let name: String
        /// The state's start ("Working" also matches "Working, 40%"); `nil`: any state.
        public let state: String?

        public init(name: String, state: String?) {
            self.name = name
            self.state = state
        }
    }

    public let entries: [Entry]

    public init(entries: [Entry]) {
        self.entries = entries
    }

    static let entrySeparator: Character = ";"
    static let stateSeparator: Character = "="
    /// An empty list: `none`.
    public static let noRows = "none"

    /// The spec, or `nil` when an entry has no name.
    public init?(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard trimmed != Self.noRows else {
            entries = []
            return
        }
        var parsed: [Entry] = []
        for part in trimmed.split(separator: Self.entrySeparator) {
            let pieces = part.split(separator: Self.stateSeparator, maxSplits: 1, omittingEmptySubsequences: false)
                .map {
                    $0.trimmingCharacters(in: .whitespaces)
                }
            guard let name = pieces.first, !name.isEmpty else { return nil }
            let state = pieces.count > 1 && !pieces[1].isEmpty ? pieces[1] : nil
            parsed.append(Entry(name: name, state: state))
        }
        guard !parsed.isEmpty else { return nil }
        entries = parsed
    }

    /// Whether `rows` are exactly these entries, in this order.
    public func matches(_ rows: [L2MenuBarRow]) -> Bool {
        rows.count == entries.count && zip(rows, entries).allSatisfy { row, entry in
            row.name == entry.name && (entry.state.map { row.state.hasPrefix($0) } ?? true)
        }
    }

    /// `beta=Needs you; alpha=Working` as written, for the verdict's fact.
    public var text: String {
        entries.isEmpty ? Self.noRows : entries.map { entry in
            entry.state.map { "\(entry.name)=\($0)" } ?? entry.name
        }.joined(separator: "; ")
    }

    /// The rows read, in the same form.
    public static func describe(_ rows: [L2MenuBarRow]) -> String {
        rows.isEmpty ? noRows : rows.map { "\($0.name)=\($0.state)" }.joined(separator: "; ")
    }
}

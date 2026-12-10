/// What the Go to Line field accepts (pure): `N` or `N:C`, 1-based, surrounding whitespace ignored. A line or column
/// past the end is not an error here: the editor clamps it (`EditorBuffer.goTo(line:column:)`).
struct LineColumnQuery: Equatable, Sendable {
    private static let separator: Character = ":"

    let line: Int
    let column: Int

    /// The target of `text`; `nil` unless it is a positive line number, optionally followed by `:` and a positive
    /// column.
    init?(_ text: String) {
        let parts = text.trimmingCharacters(in: .whitespaces)
            .split(separator: Self.separator, omittingEmptySubsequences: false)
        guard (1 ... 2).contains(parts.count), let line = Self.positive(parts[0]) else {
            return nil
        }
        guard parts.count == 2 else {
            self.init(line: line, column: 1)
            return
        }
        guard let column = Self.positive(parts[1]) else {
            return nil
        }
        self.init(line: line, column: column)
    }

    init(line: Int, column: Int) {
        self.line = line
        self.column = column
    }

    /// A number of ASCII digits only (no sign, no spaces) that is at least 1.
    private static func positive(_ part: Substring) -> Int? {
        guard !part.isEmpty, part.allSatisfy(\.isASCII), part.allSatisfy(\.isNumber), let value = Int(part),
              value >= 1
        else {
            return nil
        }
        return value
    }
}

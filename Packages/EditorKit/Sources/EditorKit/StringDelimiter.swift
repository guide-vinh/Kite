/// One kind of string literal in a code language.
struct StringDelimiter: Sendable, Hashable {
    let open: [UInt16]
    let close: [UInt16]
    /// The string may continue on the next line (`LineState.multiLineString`).
    let isMultiLine: Bool
    /// A backslash escapes the next character.
    let allowsEscapes: Bool

    init(_ open: String, close: String? = nil, multiLine: Bool = false, escapes: Bool = true) {
        self.open = Array(open.utf16)
        self.close = Array((close ?? open).utf16)
        isMultiLine = multiLine
        allowsEscapes = escapes
    }
}

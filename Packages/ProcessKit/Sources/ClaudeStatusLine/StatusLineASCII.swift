/// The bytes JSON counts as whitespace.
enum StatusLineASCII {
    private static let whitespace: Set<UInt8> = [
        UInt8(ascii: " "),
        UInt8(ascii: "\t"),
        UInt8(ascii: "\n"),
        UInt8(ascii: "\r"),
    ]

    static func isWhitespace(_ byte: UInt8) -> Bool {
        whitespace.contains(byte)
    }
}

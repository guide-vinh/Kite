import Testing

/// A screen size, a byte stream written by us from ECMA-48 / xterm `ctlseqs`, and the name of its golden file
/// (`Fixtures/screen/<name>.txt`). With `includeScrollback`, the golden also holds the scrollback lines.
struct ScreenFixture: Sendable, CustomTestStringConvertible {
    let name: String
    let columns: Int
    let rows: Int
    let bytes: [UInt8]
    let includeScrollback: Bool

    init(_ name: String, columns: Int, rows: Int, includeScrollback: Bool = false, _ parts: [[UInt8]]) {
        self.name = name
        self.columns = columns
        self.rows = rows
        self.includeScrollback = includeScrollback
        bytes = parts.flatMap(\.self)
    }

    var testDescription: String {
        name
    }
}

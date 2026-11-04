import Testing

/// A screen size, a byte stream written by us from ECMA-48 / xterm `ctlseqs`, and the name of its golden file
/// (`Fixtures/screen/<name>.txt`).
struct ScreenFixture: Sendable, CustomTestStringConvertible {
    let name: String
    let columns: Int
    let rows: Int
    let bytes: [UInt8]

    init(_ name: String, columns: Int, rows: Int, _ parts: [[UInt8]]) {
        self.name = name
        self.columns = columns
        self.rows = rows
        bytes = parts.flatMap(\.self)
    }

    var testDescription: String {
        name
    }
}

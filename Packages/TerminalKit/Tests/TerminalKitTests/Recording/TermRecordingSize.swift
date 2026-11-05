/// A terminal size in cells, written `<rows>x<columns>` in a `.termrec` file.
struct TermRecordingSize: Equatable, Sendable {
    var rows: UInt16
    var columns: UInt16

    /// The `.termrec` text form, e.g. `24x80`.
    var text: String {
        "\(rows)x\(columns)"
    }

    init(rows: UInt16, columns: UInt16) {
        self.rows = rows
        self.columns = columns
    }

    /// Parses `<rows>x<columns>`; `nil` when a part is missing, non-numeric, zero or too large.
    init?(text: some StringProtocol) {
        let parts = text.split(separator: "x", omittingEmptySubsequences: false)
        guard parts.count == 2,
              let rows = UInt16(parts[0]), let columns = UInt16(parts[1]),
              rows > 0, columns > 0
        else {
            return nil
        }
        self.init(rows: rows, columns: columns)
    }
}

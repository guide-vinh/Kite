import Foundation

/// Whether a terminal's text shows a text that may sit across a soft wrap. The terminal's accessibility value has a
/// newline at every wrapped row, so `tm3/tg.txt` typed at a row's end reads `tm3/tg.tx`, newline, `t` (hosted run
/// 50473986852, h3-straight). Only a row as long as the text's longest row can have wrapped, so shorter rows are never
/// joined with the next one.
public enum TerminalWrapReading {
    public static func shows(_ wanted: String, in text: String) -> Bool {
        text.contains(wanted) || unwrapped(text).contains(wanted)
    }

    /// `text` with each full-width row joined to the row after it.
    static func unwrapped(_ text: String) -> String {
        let rows = text.split(separator: "\n", omittingEmptySubsequences: false)
        let width = rows.map(\.count).max() ?? 0
        var joined = ""
        for (index, row) in rows.enumerated() {
            joined += row
            if index < rows.count - 1, row.count < width || width == 0 {
                joined += "\n"
            }
        }
        return joined
    }
}

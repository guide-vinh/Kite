import CoreKit
import Foundation

/// The content of one saved-output file (FR-TERM-25): a header line with the save time, then the plain text.
///
///     kite-scrollback 1 <seconds since 1970>\n
///     <text>
///
/// The importer strips the header; a file without a well-formed header is not Kite's and is refused.
enum TerminalScrollbackFile {
    static let magic = "kite-scrollback"
    static let version = 1

    static func encode(_ text: String, savedAt: Date) -> Data {
        let seconds = String(format: "%.3f", locale: Locale(identifier: "en_US_POSIX"), savedAt.timeIntervalSince1970)
        return Data("\(magic) \(version) \(seconds)\n\(text)".utf8)
    }

    /// The text and save time of `data`; `nil` when it is not UTF-8 or the header is missing or malformed.
    static func decode(_ data: Data) -> TerminalSavedScrollback? {
        guard let content = String(data: data, encoding: .utf8),
              let newline = content.firstIndex(of: "\n")
        else {
            return nil
        }
        let fields = content[..<newline].split(separator: " ", omittingEmptySubsequences: false)
        guard fields.count == 3, fields[0] == magic, fields[1] == String(version),
              let seconds = Double(fields[2]), seconds.isFinite
        else {
            return nil
        }
        let text = String(content[content.index(after: newline)...])
        return TerminalSavedScrollback(text: text, savedAt: Date(timeIntervalSince1970: seconds))
    }
}

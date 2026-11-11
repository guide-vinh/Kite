import Foundation
import TerminalCore

/// What both engines feed a restored tab before its shell starts (brief 49 Peer 5, FR-TERM-25): the saved text,
/// sanitized, then the dim "Restored <date, time>" line (`TerminalRestoredText`, `TerminalRestoreStrings`). Feeding it
/// is not user input and holds no sequence that rings, titles, links or marks anything.
public enum TerminalRestoredScrollback {
    /// The bytes for `text` restored at `date`; empty for `nil` or a text with nothing left after sanitizing.
    public static func bytes(
        for text: String?,
        restoredAt date: Date,
        locale: Locale,
        bundle: Bundle? = nil
    ) -> [UInt8] {
        guard let text, !text.isEmpty else {
            return []
        }
        let label = TerminalRestoreStrings.separator(restoredAt: date, locale: locale, bundle: bundle)
        return TerminalRestoredText.bytes(of: text, separatorLabel: label)
    }
}

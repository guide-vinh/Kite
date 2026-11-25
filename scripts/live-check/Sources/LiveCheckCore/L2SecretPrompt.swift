import Foundation

/// The password prompt L2.sec.prompt types into a Kite-engine tab: `read -s` (echo off, canonical: what FR-TERM-88
/// detects), bounded by its own timeout so it ends even if the posted Return never arrives, then a marker saying how
/// it ended. Nothing secret is typed: only Return.
public enum L2SecretPrompt {
    static let markerPrefix = "L2-sec:"
    public static let returnWord = "return"
    public static let timeoutWord = "timeout"

    /// `read -s -t <seconds> l2_secret && printf 'L2-sec:%s\n' return || printf 'L2-sec:%s\n' timeout`. The echo of
    /// the typed line shows `'L2-sec:%s\n' return`, never `L2-sec:return`.
    public static func command(timeoutSeconds: Int) -> String {
        "read -s -t \(timeoutSeconds) l2_secret && printf '\(markerPrefix)%s\\n' \(returnWord) "
            + "|| printf '\(markerPrefix)%s\\n' \(timeoutWord)"
    }

    /// How the prompt ended, from the terminal text: `return`, `timeout`, or `nil` (not yet).
    public static func ending(in text: String) -> String? {
        for line in text.split(whereSeparator: \.isNewline).reversed() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed == markerPrefix + returnWord {
                return returnWord
            }
            if trimmed == markerPrefix + timeoutWord {
                return timeoutWord
            }
        }
        return nil
    }
}

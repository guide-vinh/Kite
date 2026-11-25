import Foundation

/// The harmless shell loop a V1 check types into a project's terminal (`printf` and `sleep` only) and the reading of
/// its output: lines `V1-<tag> <n>`, one per second. The typed command itself never matches (its echo shows
/// `'V1-%s %d\n'`, not `V1-<tag> <digits>`).
public enum V1Ticker {
    /// The command line, without the Return. `interval` is the `sleep` argument in seconds.
    public static func command(tag: String, interval: String = "1") -> String {
        "i=0; while :; do i=$((i+1)); printf 'V1-%s %d\\n' \(tag) \"$i\"; sleep \(interval); done"
    }

    /// The highest count printed for `tag` in a terminal's text, or `nil` when none shows.
    public static func lastCount(in text: String, tag: String) -> Int? {
        let prefix = "V1-\(tag) "
        var best: Int?
        for line in text.split(whereSeparator: \.isNewline) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix(prefix), let value = Int(trimmed.dropFirst(prefix.count)) else { continue }
            best = max(best ?? value, value)
        }
        return best
    }

    /// The line a check prints once to prove the shell answers (`printf 'V1-%s\n' <tag>` shows `V1-<tag>`).
    public static func markerCommand(tag: String) -> String {
        "printf 'V1-%s\\n' \(tag)"
    }

    /// `true` when the marker printed by `markerCommand(tag:)` is on a line of its own.
    public static func showsMarker(in text: String, tag: String) -> Bool {
        text.split(whereSeparator: \.isNewline).contains { $0.trimmingCharacters(in: .whitespaces) == "V1-\(tag)" }
    }
}

import Foundation

/// The Codex date folders (`sessions/YYYY/MM/DD`) around a process start (step 52): from
/// `ProcessKitLimits.codexDayFoldersBeforeStart` days before its day to `codexDayFoldersAfterStart` days after, in
/// the calendar's time zone (Codex names them by local date). Pure.
enum CodexDayFolders {
    static let sessionsFolder = "sessions"
    static let rolloutPrefix = "rollout-"
    static let rolloutExtension = "jsonl"
    private static let yearDigits = 4
    private static let dayDigits = 2

    static func folders(codexHome: URL, around start: Date, calendar: Calendar) -> [URL] {
        let offsets = -ProcessKitLimits.codexDayFoldersBeforeStart ... ProcessKitLimits.codexDayFoldersAfterStart
        return folders(codexHome: codexHome, day: start, offsets: offsets, calendar: calendar)
    }

    /// The `count` date folders up to the one after `end`'s day (a time zone ahead of the calendar's).
    static func folders(codexHome: URL, endingAt end: Date, count: Int, calendar: Calendar) -> [URL] {
        folders(codexHome: codexHome, day: end, offsets: 2 - count ... 1, calendar: calendar)
    }

    private static func folders(codexHome: URL, day: Date, offsets: ClosedRange<Int>, calendar: Calendar) -> [URL] {
        let sessions = codexHome.appending(path: sessionsFolder, directoryHint: .isDirectory)
        let startDay = calendar.startOfDay(for: day)
        return offsets.compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: startDay) else {
                return nil
            }
            let parts = calendar.dateComponents([.year, .month, .day], from: day)
            guard let year = parts.year, let month = parts.month, let dayOfMonth = parts.day else {
                return nil
            }
            return sessions
                .appending(path: padded(year, yearDigits), directoryHint: .isDirectory)
                .appending(path: padded(month, dayDigits), directoryHint: .isDirectory)
                .appending(path: padded(dayOfMonth, dayDigits), directoryHint: .isDirectory)
        }
    }

    /// Whether `file` is named like a rollout (`rollout-….jsonl`).
    static func isRollout(_ file: URL) -> Bool {
        file.lastPathComponent.hasPrefix(rolloutPrefix) && file.pathExtension == rolloutExtension
    }

    private static func padded(_ value: Int, _ digits: Int) -> String {
        let text = String(value)
        return String(repeating: "0", count: max(0, digits - text.count)) + text
    }
}

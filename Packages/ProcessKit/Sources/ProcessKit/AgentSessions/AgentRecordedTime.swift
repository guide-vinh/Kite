import Foundation

/// A time as the AI tools write it: epoch milliseconds (Claude Code's pid file) or an ISO-8601 string with or without
/// fractional seconds (transcripts, rollouts). `date` is `nil` for anything else; decoding never fails on it.
struct AgentRecordedTime: Decodable, Sendable, Equatable {
    let date: Date?

    private static let millisecondsPerSecond: Double = 1000

    init(date: Date?) {
        self.date = date
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let milliseconds = try? container.decode(Double.self) { // `try?`: a string is tried next
            date = Date(timeIntervalSince1970: milliseconds / Self.millisecondsPerSecond)
        } else if let text = try? container.decode(String.self) { // `try?`: anything else has no date
            date = Self.date(fromISO8601: text)
        } else {
            date = nil
        }
    }

    /// `2026-11-21T00:22:56.278Z` or `2026-11-21T00:22:56Z`; `nil` otherwise.
    static func date(fromISO8601 text: String) -> Date? {
        let fractional = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        // `try?`: a malformed time is the absence of one (lines are skipped, never thrown on).
        if let date = try? fractional.parse(text) {
            return date
        }
        return try? Date.ISO8601FormatStyle().parse(text) // `try?`: as above
    }
}

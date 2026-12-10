import Foundation

/// What the commit area reads from a message (git spec §6). Pure. The limits are soft: nothing here blocks a commit.
struct CommitMessageMetrics: Sendable, Equatable {
    /// The counter's colour.
    enum Tier: Sendable, Equatable {
        /// Up to the soft limit.
        case within
        /// Past it, up to the hard limit.
        case long
        /// Past the hard limit: the summary also gets a dotted underline.
        case tooLong
    }

    /// The message's first line.
    let summary: String
    /// In UTF-16 units: the first line, for styling the text view.
    let summaryRange: NSRange
    /// Where the body starts, after the first blank line; `nil` when there is none.
    let bodyStart: Int?

    init(message: String) {
        let text = message as NSString
        var end = 0
        text.getLineStart(nil, end: nil, contentsEnd: &end, for: NSRange(location: 0, length: 0))
        summaryRange = NSRange(location: 0, length: end)
        summary = text.substring(with: summaryRange)
        bodyStart = Self.bodyStart(in: text)
    }

    /// In characters, as a person counts them.
    var length: Int {
        summary.count
    }

    var tier: Tier {
        switch length {
        case ...Limits.commitSummarySoftLimit: .within
        case ...Limits.commitSummaryHardLimit: .long
        default: .tooLong
        }
    }

    var hasDottedUnderline: Bool {
        tier == .tooLong
    }

    /// In UTF-16 units: the summary's characters past the hard limit, which get the dotted underline (UX2-26: an
    /// underline under the whole summary read as spelling errors); `nil` within the limit.
    var overflowRange: NSRange? {
        guard hasDottedUnderline else { return nil }
        let start = summary.index(summary.startIndex, offsetBy: Limits.commitSummaryHardLimit)
        let offset = summary.utf16.distance(from: summary.utf16.startIndex, to: start)
        return NSRange(location: summaryRange.location + offset, length: summaryRange.length - offset)
    }

    var isSummaryEmpty: Bool {
        summary.allSatisfy(\.isWhitespace)
    }

    private static func bodyStart(in text: NSString) -> Int? {
        var location = 0
        var isFirstLine = true
        while location < text.length {
            let line = text.lineRange(for: NSRange(location: location, length: 0))
            let isBlank = text.substring(with: line).allSatisfy(\.isWhitespace)
            location = NSMaxRange(line)
            if isBlank, !isFirstLine {
                return location < text.length ? location : nil
            }
            isFirstLine = false
        }
        return nil
    }
}

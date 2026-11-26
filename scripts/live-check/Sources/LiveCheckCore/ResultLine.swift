import Foundation

/// One check's result as one line: status, id, title, reason, screenshot path (`-` when none). Line breaks and tabs
/// in any field become spaces, so a line never breaks.
public struct ResultLine: Sendable, Equatable {
    public static let separator = " | "
    public static let noScreenshot = "-"

    public let id: String
    public let title: String
    public let outcome: CheckOutcome
    public let screenshotPath: String?
    /// Parts only a person can verify (`CheckDefinition.manualParts`), appended to the reason.
    public let manualParts: [String]

    public init(
        id: String,
        title: String,
        outcome: CheckOutcome,
        screenshotPath: String?,
        manualParts: [String] = []
    ) {
        self.id = id
        self.title = title
        self.outcome = outcome
        self.screenshotPath = screenshotPath
        self.manualParts = manualParts
    }

    public var reasonText: String {
        let manual = manualParts.isEmpty ? "" : "; needs a person: " + manualParts.joined(separator: "; ")
        return outcome.reason + manual
    }

    /// Plain text line (results.txt and the console).
    public var text: String {
        [outcome.status, id, title, reasonText, screenshotPath ?? Self.noScreenshot]
            .map(Self.singleLine)
            .joined(separator: Self.separator)
    }

    /// Markdown list item (results.md).
    public var markdown: String {
        let box = switch outcome {
        case .pass: "[x]"
        case .fail: "[ ]"
        case .needsPerson, .notRun, .queued: "[-]"
        }
        let shot = screenshotPath.map { " (`\(Self.singleLine($0))`)" } ?? ""
        return "- \(box) **\(Self.singleLine(id))** \(Self.singleLine(title)): \(outcome.status), "
            + Self.singleLine(reasonText) + shot
    }

    static func singleLine(_ text: String) -> String {
        text.components(separatedBy: .newlines).joined(separator: " ").replacingOccurrences(of: "\t", with: " ")
    }
}

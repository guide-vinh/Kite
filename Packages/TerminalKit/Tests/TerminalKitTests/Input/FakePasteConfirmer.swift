import AppKit
@testable import TerminalKit

/// A `TerminalPasteConfirming` that records every call and answers `answer` (brief T11 B tests).
@MainActor
final class FakePasteConfirmer: TerminalPasteConfirming {
    var answer: Bool
    private(set) var confirmedLineCounts: [Int] = []
    private(set) var tooLargeReports: [(byteCount: Int, limit: Int)] = []

    init(answer: Bool = true) {
        self.answer = answer
    }

    func confirmPaste(lineCount: Int, for _: NSView) async -> Bool {
        confirmedLineCounts.append(lineCount)
        return answer
    }

    func reportPasteTooLarge(byteCount: Int, limit: Int, for _: NSView) async {
        tooLargeReports.append((byteCount, limit))
    }
}

import Foundation

/// The scrollback caps applied while reflow collects lines newest first (brief T13 item 5). Keeping lines until the
/// first one that would break a cap keeps exactly the lines `TerminalScrollback.append` keeps when the same lines are
/// appended oldest first: the longest run of newest lines within both caps.
struct ReflowScrollbackBudget: Sendable {
    let lineCap: Int
    let byteCap: Int
    private(set) var lineCount = 0
    private(set) var byteCount = 0
    /// True once a line was refused or the line cap is reached: every older line is dropped too.
    private(set) var isClosed: Bool

    init(lineCap: Int, byteCap: Int) {
        self.lineCap = lineCap
        self.byteCap = byteCap
        isClosed = lineCap <= 0
    }

    /// Counts `line` (the next older one) and returns true when it still fits both caps; otherwise closes.
    mutating func admit(_ line: TerminalScrollbackLine) -> Bool {
        let bytes = line.byteEstimate
        guard !isClosed, lineCount < lineCap, byteCount + bytes <= byteCap else {
            isClosed = true
            return false
        }
        lineCount += 1
        byteCount += bytes
        isClosed = lineCount >= lineCap
        return true
    }
}

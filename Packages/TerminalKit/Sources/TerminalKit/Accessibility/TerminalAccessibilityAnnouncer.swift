/// Which new output a terminal view announces to VoiceOver (brief T15). Pure: the view feeds it each frame's cursor
/// line (absolute line numbers, `TerminalLineNumbers`) and asks for the announcement when the rate limiter allows.
///
/// - **Passed lines:** when the cursor moves down, the lines it left (from its previous line to the line above it)
///   are complete output: their text is collected as the frame comes, while the rows are still on screen. Lines
///   that already scrolled off the top in the same frame are skipped.
/// - **Cursor line:** a frame that changed the cursor's row marks it; its text is read when the announcement is made.
///   A line announced while it was still being written is announced again later only with what was added.
/// - **Echo of typing:** a change on the cursor line within `echoInterval` after typed input is the echo of that
///   typing: it is not announced, and neither is that line when the cursor later leaves it (unless output changes
///   it again after the interval). Only the cursor line is treated so; lines output passes are always announced.
/// - The collected text is capped at `maxLength` characters, cut at a cluster boundary.
/// - A screen switch, or the first frame after `reset()`, only starts tracking: nothing before it is announced.
struct TerminalAccessibilityAnnouncer: Sendable, Equatable {
    let maxLength: Int
    let echoInterval: Duration
    /// The cursor's absolute line at the last frame; nil while not tracking.
    private(set) var cursorLine: Int?
    private(set) var isAlternateScreen = false
    /// Text of lines the cursor passed since the last announcement.
    private(set) var pendingLines: [String] = []
    /// Characters in `pendingLines` (with separators); collecting stops at `maxLength`.
    private(set) var pendingCount = 0
    /// Output changed the cursor line since the last announcement.
    private(set) var isCursorLineChanged = false
    /// The line whose last change was the echo of typing.
    private(set) var echoLine: Int?
    /// The cursor line as last announced (its text then), so a later announcement adds only what is new.
    private(set) var announcedLine: Int?
    private(set) var announcedText = ""
    /// When typed input last left the view.
    private(set) var lastTypedInput: ContinuousClock.Instant?

    init(
        maxLength: Int = TerminalKitLimits.maxAccessibilityAnnouncementLength,
        echoInterval: Duration = TerminalKitTiming.accessibilityNotifyInterval
    ) {
        self.maxLength = maxLength
        self.echoInterval = echoInterval
    }

    /// Something is waiting to be announced.
    var hasPending: Bool {
        !pendingLines.isEmpty || isCursorLineChanged
    }

    /// Typed input (keys, IME text, paste) left the view at `now`.
    mutating func noteTypedInput(at now: ContinuousClock.Instant) {
        lastTypedInput = now
    }

    /// Stops tracking and drops what was collected (VoiceOver off, or the view not focused or not on screen); the
    /// time of the last typed input is kept.
    mutating func reset() {
        let typed = lastTypedInput
        self = Self(maxLength: maxLength, echoInterval: echoInterval)
        lastTypedInput = typed
    }

    /// One frame. `lineText` gives the text of an absolute line still on screen (nil otherwise).
    mutating func take(
        cursorLine new: Int,
        screenFirstLine: Int,
        isAlternateScreen alternate: Bool,
        cursorLineChanged changed: Bool,
        now: ContinuousClock.Instant,
        lineText: (Int) -> String?
    ) {
        guard let old = cursorLine, alternate == isAlternateScreen else {
            reset()
            cursorLine = new
            isAlternateScreen = alternate
            return
        }
        if new > old {
            for line in max(old, screenFirstLine) ..< new where line != echoLine {
                appendPassed(line: line, text: lineText(line))
            }
        }
        if new != old {
            isCursorLineChanged = false
            echoLine = echoLine.flatMap { $0 > new ? $0 : nil }
        }
        if changed {
            let isEcho = lastTypedInput.map { now - $0 <= echoInterval } ?? false
            echoLine = isEcho ? new : (echoLine == new ? nil : echoLine)
            isCursorLineChanged = !isEcho
        }
        cursorLine = new
    }

    /// The announcement for what was collected, with `cursorLineText` (the cursor line now) when output changed it;
    /// nil when there is nothing to say. Clears what was collected.
    mutating func takeAnnouncement(cursorLineText: String?) -> String? {
        var parts = pendingLines
        if isCursorLineChanged, let cursorLine, let text = cursorLineText {
            let added = newText(of: text, onLine: cursorLine)
            announcedLine = cursorLine
            announcedText = text
            if !Self.isBlank(added) {
                parts.append(added)
            }
        }
        pendingLines = []
        pendingCount = 0
        isCursorLineChanged = false
        let joined = parts.joined(separator: "\n")
        return Self.isBlank(joined) ? nil : String(joined.prefix(maxLength))
    }

    private mutating func appendPassed(line: Int, text: String?) {
        guard let text else {
            return
        }
        let added = newText(of: text, onLine: line)
        if line == announcedLine {
            announcedLine = nil
            announcedText = ""
        }
        guard !Self.isBlank(added), pendingCount < maxLength else {
            return
        }
        pendingLines.append(added)
        pendingCount += added.count + 1
    }

    /// `text` without the part already announced for `line`.
    private func newText(of text: String, onLine line: Int) -> String {
        guard line == announcedLine, !announcedText.isEmpty, text.hasPrefix(announcedText) else {
            return text
        }
        return String(text.dropFirst(announcedText.count))
    }

    private static func isBlank(_ text: String) -> Bool {
        text.allSatisfy(\.isWhitespace)
    }
}

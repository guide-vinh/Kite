import AppKit
import TerminalCore

/// Accessibility notifications of the own terminal view (brief T15, spec TE-A11Y-03), each kind rate-limited by its
/// own `TerminalAccessibilityRateLimiter` on the view's `currentTime` clock: `.valueChanged` after a frame that
/// changed rows or after the viewport scrolled, `.selectedTextChanged` when the cursor or the selection moved, and
/// `.announcementRequested` with new output while VoiceOver runs and the view is focused and on screen
/// (`TerminalAccessibilityAnnouncer`). With VoiceOver off nothing is collected for announcements.
extension TerminalGridView {
    typealias AccessibilityLimiter = WritableKeyPath<TerminalAccessibilityState, TerminalAccessibilityRateLimiter>

    /// After a frame was applied and the viewport followed it (`renderNextFrame`).
    func accessibilityDidTake(_ frame: TerminalFrame, lines: TerminalLineNumbers) {
        if frame.redrawsEverything || frame.shiftedLines > 0 || !frame.renderRows.isEmpty {
            accessibilityValueDidChange()
        }
        if frame.cursorChanged {
            accessibilitySelectionDidChange()
        }
        collectAnnouncement(frame, lines: lines)
    }

    /// The visible text changed (a frame, the viewport scrolled).
    func accessibilityValueDidChange() {
        requestAccessibilityPost(\.valueLimiter) { view in
            view.accessibility.post(view, .valueChanged, nil)
        }
    }

    /// The cursor or the selection moved.
    func accessibilitySelectionDidChange() {
        requestAccessibilityPost(\.selectionLimiter) { view in
            view.accessibility.post(view, .selectedTextChanged, nil)
        }
    }

    /// Typed input left the view: a change on the cursor line right after it is its echo (not announced).
    func accessibilityNoteTypedInput() {
        accessibility.announcer.noteTypedInput(at: currentTime())
    }

    /// Whether new output is announced: VoiceOver runs (asked first, so nothing else is read while it is off), the
    /// view is on screen, its window is key and it is the first responder.
    var isAnnouncingOutput: Bool {
        accessibility.isVoiceOverRunning() && isOnScreen && isWindowKey(window) && window?.firstResponder === self
    }

    /// Posts now, schedules the one trailing post or folds the change into the scheduled one.
    func requestAccessibilityPost(
        _ limiter: AccessibilityLimiter, _ post: @escaping @MainActor @Sendable (TerminalGridView) -> Void
    ) {
        switch accessibility[keyPath: limiter].request(now: currentTime()) {
        case .postNow:
            post(self)
        case let .scheduleTrailing(after: delay):
            accessibility.schedule(delay) { [weak self] in
                guard let self else {
                    return
                }
                accessibility[keyPath: limiter].trailingDidFire(now: currentTime())
                post(self)
            }
        case .wait:
            break
        }
    }

    /// Feeds the frame's cursor line to the announcer (or stops it when output is not announced now).
    private func collectAnnouncement(_ frame: TerminalFrame, lines: TerminalLineNumbers) {
        guard isAnnouncingOutput else {
            if accessibility.announcer.cursorLine != nil {
                accessibility.announcer.reset()
            }
            return
        }
        let screenRows = rows
        let first = lines.screenFirstLine
        accessibility.announcer.take(
            cursorLine: first + cursor.row,
            screenFirstLine: first,
            isAlternateScreen: lines.isAlternateScreen,
            cursorLineChanged: frame.redrawsEverything || frame.renderRows.contains { $0.index == cursor.row },
            now: currentTime()
        ) { line in
            screenRows.indices.contains(line - first)
                ? TerminalAccessibilityText.lineText(of: screenRows[line - first].row) : nil
        }
        if accessibility.announcer.hasPending {
            requestAccessibilityPost(\.announcementLimiter) { $0.postAnnouncement() }
        }
    }

    /// Posts what the announcer collected, capped, at medium priority; drops it when output is no longer announced.
    func postAnnouncement() {
        guard isAnnouncingOutput else {
            accessibility.announcer.reset()
            return
        }
        let cursorText = rows.indices.contains(cursor.row)
            ? TerminalAccessibilityText.lineText(of: rows[cursor.row].row) : nil
        guard let text = accessibility.announcer.takeAnnouncement(cursorLineText: cursorText) else {
            return
        }
        accessibility.post(window ?? self, .announcementRequested, [
            .announcement: text,
            .priority: NSAccessibilityPriorityLevel.medium.rawValue,
        ])
    }
}

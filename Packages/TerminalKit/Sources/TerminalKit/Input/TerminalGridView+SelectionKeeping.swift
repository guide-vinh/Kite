import AppKit
import TerminalCore

/// Keeping the selection while a program redraws (brief KE-A, the SEL1 rule on the own engine): output keeps it while
/// its selected characters are unchanged (`TerminalSelectionSnapshot`, read again only for the selected rows a frame
/// dirtied); a frame never clears it while a selecting press is under way, and the release checks it once before copy
/// on select.
///
/// Fix round 1:
/// - Every check reads a screen copied in one lock hold with what it judges (the frame's own state, or the state at
///   the release or timer), so a feed on another thread can never show it a half-drawn frame. A screen copied while
///   synchronized output (2026) is set is half drawn by definition: a snapshot read from it is stale and taken again
///   from the next published frame without 2026, and a check on it is owed to that frame (as a full check).
/// - Other text clears the selection only when a check at least `TerminalKitTiming.selectionOutputCheckDelay` later
///   still finds it (the next frame after the delay, or a one-shot timer when no frame comes): a program without 2026
///   can have a frame's erase and rewrite land in two frames. A match in between cancels the clear. Changes of
///   screen size or kind and lines leaving the buffer still clear at once.
extension TerminalGridView {
    /// Reads the selected text of the new selection's on-screen lines (from `selection`'s `didSet`).
    func takeSelectionSnapshot() {
        selectionKeeping.reset()
        guard let selection else {
            selectionSnapshot = nil
            return
        }
        retakeSelectionSnapshot(selection, from: engine.snapshot())
    }

    /// False when the frame clears the selection; true without a selection and during a selecting press. `screen` is
    /// the frame's own state (nil only when the frame was taken without a selection).
    func frameKeepsSelection(_ frame: TerminalFrame, screen: TerminalScreen?) -> Bool {
        guard let selection, let screen else {
            return true
        }
        guard selectionSnapshot?.selection == selection else {
            return false
        }
        if selectionKeeping.isSnapshotStale {
            if !screen.modes.synchronizedOutput {
                retakeSelectionSnapshot(selection, from: screen)
            }
            return true
        }
        guard mouse.gesture != .selecting else {
            return true
        }
        let changes = frame.changes
        return judgeSelection(
            on: screen,
            dirtyRows: changes.needsFullRedraw ? nil : changes.dirtyRows,
            scrollbackCleared: changes.scrollbackCleared
        )
    }

    /// At the release of a selecting press: the frames during the press did not check the selection, so every
    /// on-screen selected line (and every line that left the screen) is checked once against the buffer now; then copy
    /// on select runs, or waits for a later check to keep the selection when this one found other text.
    func finishSelectionPress() {
        if let selection, selectionSnapshot?.selection == selection {
            let screen = engine.snapshot()
            if selectionKeeping.isSnapshotStale {
                if !screen.modes.synchronizedOutput {
                    retakeSelectionSnapshot(selection, from: screen)
                }
            } else if !judgeSelection(on: screen, dirtyRows: nil, scrollbackCleared: false) {
                clearSelectionAfterOutput()
                return
            }
        }
        // A click without a drag left an empty selection (cleared highlight, anchor for Shift-click): no copy.
        guard hasSelection, inputBehavior().copiesOnSelect else {
            return
        }
        if selectionKeeping.clearPendingSince != nil {
            selectionKeeping.copiesWhenKept = true
        } else {
            copy(nil)
        }
    }

    /// The pending clear's timer: no frame came before the delay ended, so the buffer is checked now.
    func selectionCheckTimerDidFire() {
        selectionKeeping.checkTimer = nil
        guard selection != nil, mouse.gesture != .selecting, selectionKeeping.clearPendingSince != nil else {
            return
        }
        if !judgeSelection(on: engine.snapshot(), dirtyRows: nil, scrollbackCleared: false) {
            clearSelectionAfterOutput()
        }
    }

    /// Drops the selection output changed, redraws and tells accessibility.
    func clearSelectionAfterOutput() {
        selection = nil
        invalidate([bounds])
        accessibilitySelectionDidChange()
    }

    private func retakeSelectionSnapshot(_ selection: TerminalSelection, from screen: TerminalScreen) {
        selectionSnapshot = TerminalSelectionSnapshot(
            selection: selection,
            reader: TerminalBufferReader(screen: screen)
        )
        selectionKeeping.isSnapshotStale = screen.modes.synchronizedOutput
    }

    /// One check against `screen` (copied in one lock hold); false when the selection must go now. Under 2026 the
    /// check is owed to the next frame without it; an owed check or a pending clear reads every selected line.
    private func judgeSelection(on screen: TerminalScreen, dirtyRows: IndexSet?, scrollbackCleared: Bool) -> Bool {
        guard var snapshot = selectionSnapshot else {
            return true
        }
        if screen.modes.synchronizedOutput {
            selectionKeeping.isFullCheckOwed = true
            selectionKeeping.owedScrollbackCleared = selectionKeeping.owedScrollbackCleared || scrollbackCleared
            return true
        }
        let keeping = selectionKeeping
        let readsAll = keeping.isFullCheckOwed || keeping.clearPendingSince != nil
        let reader = TerminalBufferReader(screen: screen)
        let verdict = snapshot.check(
            after: readsAll ? nil : dirtyRows,
            scrollbackCleared: scrollbackCleared || keeping.owedScrollbackCleared,
            on: TerminalSelectionScreen(reader: reader),
            reader: { reader }
        )
        selectionSnapshot = snapshot
        selectionKeeping.isFullCheckOwed = false
        selectionKeeping.owedScrollbackCleared = false
        return resolve(verdict)
    }

    /// Kept: cancels a pending clear (and runs a copy on select the release put off). Other text: starts the delay,
    /// or ends it once it has passed.
    private func resolve(_ verdict: TerminalSelectionVerdict) -> Bool {
        let delay = TerminalKitTiming.selectionOutputCheckDelay
        switch verdict {
        case .kept:
            let copies = selectionKeeping.copiesWhenKept
            selectionKeeping.reset()
            if copies, hasSelection, inputBehavior().copiesOnSelect {
                copy(nil)
            }
            return true
        case .removed:
            return false
        case .textChanged:
            let now = currentTime()
            guard let since = selectionKeeping.clearPendingSince else {
                selectionKeeping.clearPendingSince = now
                scheduleSelectionCheck(after: delay)
                return true
            }
            let waited = now - since
            guard waited < delay else {
                return false
            }
            scheduleSelectionCheck(after: delay - waited)
            return true
        }
    }

    private func scheduleSelectionCheck(after delay: Duration) {
        selectionKeeping.checkTimer?.invalidate()
        let timer = Timer(timeInterval: delay / .seconds(1), repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.selectionCheckTimerDidFire()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        selectionKeeping.checkTimer = timer
    }
}

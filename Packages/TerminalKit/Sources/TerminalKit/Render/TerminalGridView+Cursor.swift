import AppKit
import TerminalCore

extension TerminalGridView {
    /// The drawn cursor now, or nil when hidden (DECTCEM off, or the "off" half of a blink). With marked text it is
    /// drawn after the marked text [design choice] (the renderer clamps it to the last column).
    var cursorDrawState: TerminalCursorDrawState? {
        guard blink.isCursorDrawn else {
            return nil
        }
        let position = TerminalCursorPosition(
            row: cursor.row, column: cursor.column + TerminalTextColumns.columns(of: input.markedText)
        )
        return TerminalCursorDrawState(position: position, shape: cursorStyle.shape, isHollow: !blink.isWindowKey)
    }

    /// Leaving the window also drops the backing store (its memory); the next window draws a new one in full.
    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        let center = NotificationCenter.default
        center.removeObserver(self, name: NSWindow.didBecomeKeyNotification, object: window)
        center.removeObserver(self, name: NSWindow.didResignKeyNotification, object: window)
        observeWindowVisibility(from: window, to: newWindow)
        if let newWindow {
            let selector = #selector(windowKeyStateDidChange(_:))
            center.addObserver(self, selector: selector, name: NSWindow.didBecomeKeyNotification, object: newWindow)
            center.addObserver(self, selector: selector, name: NSWindow.didResignKeyNotification, object: newWindow)
        } else {
            releaseBackingStore()
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateWindowKeyState()
        // The backing scale may differ in the new window.
        viewDidChangeBackingProperties()
    }

    @objc private func windowKeyStateDidChange(_: Notification) {
        updateWindowKeyState()
    }

    @objc private func accessibilityDisplayOptionsDidChange(_: Notification) {
        blink.isReduceMotionOn = reduceMotion()
        restartBlinkTimer()
        invalidateCursorRow()
    }

    /// Re-reads Reduce Motion whenever the display options change.
    func observeReduceMotion(_ center: NotificationCenter) {
        center.addObserver(
            self,
            selector: #selector(accessibilityDisplayOptionsDidChange(_:)),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil
        )
    }

    /// Key state changed: the cursor turns hollow (or solid again) and the blink timer starts or stops.
    func updateWindowKeyState() {
        blink.isWindowKey = isWindowKey(window)
        restartBlinkTimer()
        invalidateCursorRow()
        updateFocus()
    }

    /// Stops the blink timer and, when blinking should run, starts a new period.
    func restartBlinkTimer() {
        blinkTimer?.invalidate()
        blinkTimer = nil
        guard blink.isRunning else {
            return
        }
        let interval = TerminalKitTiming.cursorBlinkInterval / .seconds(1)
        // Runs only while the window is key; leaving the window stops it (`updateWindowKeyState`).
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.blinkTimerDidFire()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        blinkTimer = timer
    }

    /// One blink step: the cursor's overlay is shown or hidden; nothing is drawn again (round B4, `+CursorOverlay`).
    func blinkTimerDidFire() {
        if blink.tick() {
            showCursorOverlayPhase()
        }
    }

    /// The row the cursor is drawn in (moved down while scrolled up, T11); nothing when it is below the view.
    func invalidateCursorRow() {
        invalidate(rowRects(drawnRow(ofScreenRow: cursor.row).map { IndexSet(integer: $0) } ?? IndexSet()))
    }
}

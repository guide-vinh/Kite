import AppKit
import TerminalCore

/// ⌘-hover over path links on the SwiftTerm view (step 50 X4b, FR-TERM-55). SwiftTerm's `mouseMoved` and
/// `flagsChanged` are not open, so this object owns a tracking area on the view (pointer moves and exits) and, while
/// the view is in a window, a local monitor of modifier changes that never consumes the event. While ⌘ is held over a
/// path the view's `pathLocation(column:row:)` finds, its cells are underlined (`TerminalLinkUnderlineView`) and the
/// cursor is the pointing hand. A `path:line[:col]` is underlined at once (as on the Kite engine); an agent tool path
/// or a bare path only once `verifier` found it opens in the editor. Nothing is logged.
@MainActor
final class KiteTerminalPathHover: NSResponder {
    let underlineView = TerminalLinkUnderlineView(frame: .zero)
    let verifier = TerminalPathLinkVerifier()
    /// The session's project root and the shell's folder (set by `SwiftTermSession`).
    var projectRoot: String?
    var shellFolder: @MainActor () async -> URL? = { nil }
    /// The location underlined now; `nil` when none is.
    private(set) var hovered: TerminalPathLocation?
    private(set) var isCommandHeld = false
    private var pointer: CGPoint?
    private weak var view: KiteTerminalView?
    private var flagsMonitor: Any?

    /// Adds the (hidden) underline and the tracking area to `view`.
    func install(in view: KiteTerminalView) {
        self.view = view
        view.addSubview(underlineView)
        view.addTrackingArea(NSTrackingArea(
            rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self, userInfo: nil
        ))
        verifier.onResult = { [weak self] in self?.refresh() }
    }

    /// The view moved to `window` (or out of every window): the modifier monitor follows it.
    func windowDidChange(_ window: NSWindow?) {
        if let flagsMonitor {
            NSEvent.removeMonitor(flagsMonitor)
            self.flagsMonitor = nil
        }
        guard window != nil else {
            pointer = nil
            refresh()
            return
        }
        flagsMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            self?.modifiersChanged(event)
            return event
        }
    }

    /// From the tracking area, which only reports moves over the view in its own window.
    override func mouseMoved(with event: NSEvent) {
        guard let view else {
            return
        }
        pointer = view.convert(event.locationInWindow, from: nil)
        isCommandHeld = event.modifierFlags.contains(.command)
        refresh()
    }

    override func mouseExited(with _: NSEvent) {
        pointer = nil
        refresh()
    }

    /// A modifier change anywhere in the app; only one in this view's window counts.
    func modifiersChanged(_ event: NSEvent) {
        guard let view, let window = view.window, event.windowNumber == window.windowNumber else {
            return
        }
        isCommandHeld = event.modifierFlags.contains(.command)
        refresh()
    }

    /// Looks up the path under the pointer again (after a move, a modifier change, output or a scroll) and updates
    /// the underline and the cursor.
    func refresh() {
        let location = candidate()
        if location != nil {
            NSCursor.pointingHand.set()
        } else if hovered != nil, pointer != nil {
            NSCursor.iBeam.set()
        }
        hovered = location
        underlineView.frame = view?.bounds ?? .zero
        underlineView.color = view?.nativeForegroundColor ?? .textColor
        underlineView.show(location.map { view?.underlineRects(of: $0.cellRanges) ?? [] } ?? [])
    }

    /// The path under the pointer while ⌘ is held and no path press is under way, when it may be shown.
    private func candidate() -> TerminalPathLocation? {
        guard isCommandHeld, let view, view.pathLinkPress == nil, let pointer, view.bounds.contains(pointer),
              let cell = view.bufferCell(at: pointer), let location = view.pathLocation(
                  column: cell.column,
                  row: cell.row
              )
        else {
            verifier.reset()
            return nil
        }
        guard location.form.requiresProjectFile else {
            verifier.reset()
            return location
        }
        return verifier.opensInEditor(location, projectRoot: projectRoot, shellFolder: shellFolder) ? location : nil
    }

    /// Ends the monitor (the session closes).
    func close() {
        windowDidChange(nil)
    }
}

import AppKit
import os

/// Times a jump to a terminal tab (the sessions board's row, a notification, ⌃⌥⌘N; PLAN-021 track 3 A8 budget
/// `Limits.attentionJumpBudget`): from the input event that asked for it, through the router's steps, to the first
/// main run loop turn that ends with the tab's terminal view as its window's first responder. That turn's end is when
/// an Accessibility read (the live check's) or the next key stroke can see the focus.
///
/// Signposts (category of the app logger): the `FocusJump` interval with `present` and `focusMove` events, readable in
/// Instruments. Debug builds also log one line per jump with the times in milliseconds (numbers only, no names).
@MainActor
final class FocusJumpTimer {
    static let intervalName: StaticString = "FocusJump"

    private let logger: Logger
    private let signposter: OSSignposter
    private let now: () -> TimeInterval
    private var jump: Jump?
    private var observer: CFRunLoopObserver?

    private struct Jump {
        let start: TimeInterval
        let eventAge: TimeInterval?
        let state: OSSignpostIntervalState
        var marks: [(StaticString, TimeInterval)] = []
        var view: NSView?
        var firstIdle: TimeInterval?
    }

    init(logger: Logger, now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.logger = logger
        signposter = OSSignposter(logger: logger)
        self.now = now
    }

    /// A jump starts (ends any one still open). `event` is the input that asked for it, when there is one.
    func begin(event: NSEvent? = NSApp.currentEvent) {
        finish(focused: false)
        let start = now()
        let age = event.map { start - $0.timestamp }
        jump = Jump(start: start, eventAge: age, state: signposter.beginInterval(Self.intervalName))
        installObserver()
    }

    /// A step of the jump done (`present`, `focusMove`).
    func mark(_ name: StaticString) {
        guard jump != nil else { return }
        signposter.emitEvent(name)
        jump?.marks.append((name, now()))
    }

    /// The terminal view that must end up first responder.
    func expect(_ view: NSView?) {
        jump?.view = view
    }

    /// Whether a jump is being timed.
    var isTiming: Bool {
        jump != nil
    }

    /// A main run loop turn ended: the first one marks the main thread free again; the jump ends at the first one
    /// whose window has the expected view (or a view inside it) as first responder, or gives up after
    /// `Limits.focusJumpTimeout`.
    func runLoopTurnEnded() {
        guard let current = jump else { return }
        let time = now()
        if current.firstIdle == nil {
            jump?.firstIdle = time
        }
        if let view = current.view, let responder = view.window?.firstResponder as? NSView,
           responder.isDescendant(of: view)
        {
            finish(focused: true)
        } else if time - current.start > Limits.focusJumpTimeout {
            finish(focused: false)
        }
    }

    private func finish(focused: Bool) {
        guard let current = jump else { return }
        jump = nil
        removeObserver()
        signposter.endInterval(Self.intervalName, current.state)
        #if DEBUG
            let end = now()
            let ms = { (time: TimeInterval) in Int(((time - current.start) * Self.millisecondsPerSecond).rounded()) }
            let marks = current.marks.map { "\($0.0)=\(ms($0.1))" }.joined(separator: " ")
            let age = current.eventAge.map { Int(($0 * Self.millisecondsPerSecond).rounded()) } ?? -1
            logger.notice(
                """
                Focus jump: \(focused ? "focused" : "not focused", privacy: .public) after \(ms(end), privacy: .public) ms \
                (event age \(age, privacy: .public) ms, first idle \(current.firstIdle.map(ms) ?? -1, privacy: .public) ms, \
                \(marks, privacy: .public))
                """
            )
        #endif
    }

    private func installObserver() {
        guard observer == nil else { return }
        // After Core Animation's commit (its observer's order is lower), so the turn's layout and drawing are in.
        let handler: (CFRunLoopObserver?, CFRunLoopActivity) -> Void = { [weak self] _, _ in
            MainActor.assumeIsolated {
                self?.runLoopTurnEnded()
            }
        }
        guard let observer = CFRunLoopObserverCreateWithHandler(
            kCFAllocatorDefault, CFRunLoopActivity.beforeWaiting.rawValue, true, CFIndex.max, handler
        ) else { return }
        CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
        self.observer = observer
    }

    private func removeObserver() {
        guard let observer else { return }
        CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes)
        self.observer = nil
    }

    private static let millisecondsPerSecond: TimeInterval = 1000
}

import AppKit
import ObjectiveC
import os

/// DIAGNOSTIC ONLY (gate branches, never merged): logs every first-responder change of a window that showed a tab
/// rename field, with the call stack, and the rename field's lifecycle, as "FRTRACE" lines.
@MainActor
enum RenameFocusTrace {
    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "kite", category: "FRTRACE")
    nonisolated(unsafe) private static var key: UInt8 = 0
    private static var sequence = 0

    static func log(_ event: String, stack: Bool = true) {
        sequence += 1
        let seq = sequence
        let time = String(format: "%.3f", ProcessInfo.processInfo.systemUptime)
        logger.notice("FRTRACE \(seq, privacy: .public) t=\(time, privacy: .public) \(event, privacy: .public)")
        guard stack else {
            return
        }
        for (index, frame) in Thread.callStackSymbols.dropFirst().prefix(70).enumerated() {
            let trimmed = frame.split(separator: " ", omittingEmptySubsequences: true).dropFirst(3).joined(separator: " ")
            logger.notice("FRTRACE \(seq, privacy: .public) #\(index, privacy: .public) \(trimmed, privacy: .public)")
        }
    }

    static func describe(_ responder: NSResponder?) -> String {
        guard let responder else {
            return "nil"
        }
        var text = String(describing: type(of: responder))
        if let view = responder as? NSView {
            text += " hidden=\(view.isHiddenOrHasHiddenAncestor)"
            if let editor = view as? NSTextView, editor.isFieldEditor {
                text += " fieldEditorFor=\(String(describing: editor.delegate.map { type(of: $0) }))"
            }
        }
        return text
    }

    /// Observes `window`'s first responder once (the observation lives as long as the window).
    static func watch(_ window: NSWindow) {
        guard objc_getAssociatedObject(window, &key) == nil else {
            return
        }
        let observation = window.observe(\.firstResponder, options: [.old, .new]) { window, change in
            let old = change.oldValue.flatMap { $0 }
            let new = change.newValue.flatMap { $0 }
            MainActor.assumeIsolated {
                log("firstResponder \(describe(old)) -> \(describe(new)) window=\(window.title)")
            }
        }
        objc_setAssociatedObject(window, &key, observation, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        log("watch window=\(window.title) current=\(describe(window.firstResponder))", stack: false)
    }
}

/// DIAGNOSTIC ONLY: the rename field with its lifecycle traced.
final class TracedRenameField: FocusOnAppearTextField {
    override func viewWillMove(toWindow newWindow: NSWindow?) {
        RenameFocusTrace.log("field viewWillMove toWindow=\(newWindow != nil) editing=\(currentEditor() != nil)")
        super.viewWillMove(toWindow: newWindow)
    }

    override func viewDidMoveToWindow() {
        if let window {
            RenameFocusTrace.watch(window)
        }
        RenameFocusTrace.log("field viewDidMoveToWindow inWindow=\(window != nil) hidden=\(isHiddenOrHasHiddenAncestor)")
        super.viewDidMoveToWindow()
    }

    override func becomeFirstResponder() -> Bool {
        let became = super.becomeFirstResponder()
        RenameFocusTrace.log("field becomeFirstResponder -> \(became)", stack: false)
        return became
    }

    override func textDidEndEditing(_ notification: Notification) {
        RenameFocusTrace.log("field textDidEndEditing movement=\(String(describing: notification.userInfo?["NSTextMovement"]))")
        super.textDidEndEditing(notification)
    }
}

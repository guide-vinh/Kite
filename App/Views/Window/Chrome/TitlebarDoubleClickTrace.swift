import AppKit
import os

/// Debug builds only (TITLEZOOM4 diagnosis): one log line per double click the monitor sees (point, what the window's
/// hit test found, the setting's action name and what the monitor did), and one line per zoom-sized resize or
/// minimize of a window with who caused it (the monitor, or a call stack when it was not the monitor). The setting is
/// logged only as its action name (Maximize, Fill, Minimize, None), never other preference content. Release builds log
/// nothing and observe nothing. Read on the hosted runner with `log show` (`Title double click` lines).
@MainActor
final class TitlebarDoubleClickTrace {
    static let messagePrefix = "Title double click"
    /// Call-stack frames logged for a window change the monitor did not make.
    private nonisolated static let stackDepth = 14
    /// How long after a double click a window change is logged (the harness waits 1.2 to 1.5 s after its click).
    private static let followSeconds: TimeInterval = 3

    private let logger: Logger
    private var observers: [NSObjectProtocol] = []
    /// The monitor is running an action now (a resize or minimize meanwhile is its own).
    private var isPerforming = false
    private var lastClick: Date?

    init(logger: Logger) {
        self.logger = logger
        #if DEBUG
            observe()
        #endif
    }

    /// A double click the monitor saw, and whether it consumed it.
    func click(_ event: NSEvent, hit: String, raw: String?, action: TitlebarDoubleClickAction?, handled: Bool) {
        #if DEBUG
            lastClick = Date()
            let window = event.window
            let point = event.locationInWindow
            let fromTop = window.map { $0.frame.height - point.y } ?? -1
            let mask = window?.styleMask ?? []
            logger.notice(
                """
                \(Self.messagePrefix, privacy: .public): click count \(event.clickCount, privacy: .public) \
                at x \(Int(point.x), privacy: .public) top \(Int(fromTop), privacy: .public) \
                window \(window.map { String(describing: type(of: $0)) } ?? "none", privacy: .public) \
                hit \(hit, privacy: .public) raw \(raw ?? "unset", privacy: .public) \
                action \(action.map { String(describing: $0) } ?? "not read", privacy: .public) \
                resizable \(mask.contains(.resizable), privacy: .public) \
                miniaturizable \(mask.contains(.miniaturizable), privacy: .public) \
                \(handled ? "handled, consumed" : "passed on", privacy: .public)
                """
            )
        #endif
    }

    /// Marks the monitor's own action, so a window change during it is not reported as someone else's.
    func performing(_ action: TitlebarDoubleClickAction, _ body: () -> Void) {
        #if DEBUG
            logger
                .notice(
                    "\(Self.messagePrefix, privacy: .public): monitor runs \(String(describing: action), privacy: .public)"
                )
        #endif
        isPerforming = true
        body()
        isPerforming = false
    }

    #if DEBUG
        private func observe() {
            let center = NotificationCenter.default
            for name in [NSWindow.didResizeNotification, NSWindow.willMiniaturizeNotification] {
                observers.append(center.addObserver(forName: name, object: nil, queue: nil) { [weak self] note in
                    let event = note.name.rawValue
                    let stack = Thread.callStackSymbols.prefix(Self.stackDepth).joined(separator: " | ")
                    MainActor.assumeIsolated {
                        self?.windowChanged(event, stack: stack)
                    }
                })
            }
        }

        private func windowChanged(_ event: String, stack: String) {
            guard let lastClick, Date().timeIntervalSince(lastClick) < Self.followSeconds else {
                return
            }
            let by = isPerforming ? "monitor" : "other: \(stack)"
            logger
                .notice(
                    "\(Self.messagePrefix, privacy: .public): \(event, privacy: .public) by \(by, privacy: .public)"
                )
        }
    #endif
}

#if DEBUG
    import AppKit

    /// IMGLINK: the live-check hook's `click` (`LiveCheckHook`): a left click at a global Quartz point (top-left
    /// origin, "x,y" in the command's characters) with the command's modifier flags, handed straight to the view under
    /// it in the target window as `mouseDown(with:)` then `mouseUp(with:)`. Nothing goes through the window server or
    /// `NSWindow.sendEvent`, so the app is not activated and the person's pointer is not moved. The reply names the
    /// view type that took the click (never its text) and whether ⌘ was on its events.
    @MainActor
    enum LiveCheckViewClick {
        static func click(at spec: String, flags: NSEvent.ModifierFlags, in window: NSWindow) -> LiveCheckHookReply {
            let numbers = spec.split(separator: ",").compactMap { Double($0) }
            guard numbers.count == 2, let primary = NSScreen.screens.first else {
                return LiveCheckHookReply(isDone: false, detail: "no point in the command")
            }
            let onScreen = NSPoint(x: numbers[0], y: primary.frame.maxY - numbers[1])
            let point = window.convertPoint(fromScreen: onScreen)
            guard let root = window.contentView?.superview ?? window.contentView, let view = root.hitTest(point) else {
                return LiveCheckHookReply(isDone: false, detail: "no view under the point")
            }
            for kind in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                guard let event = NSEvent.mouseEvent(
                    with: kind, location: point, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
                ) else { return LiveCheckHookReply(isDone: false, detail: "no event") }
                if kind == .leftMouseDown {
                    view.mouseDown(with: event)
                } else {
                    view.mouseUp(with: event)
                }
            }
            let command = flags.contains(.command) ? "with ⌘" : "without ⌘"
            return LiveCheckHookReply(isDone: true, detail: "clicked \(String(describing: type(of: view))) \(command)")
        }
    }
#endif

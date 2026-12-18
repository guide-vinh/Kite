import AppKit

/// A double click on the empty top band of any Kite window does what System Settings says for a title bar (TITLEZOOM):
/// an app-wide local monitor for left mouse-downs. Kite's windows run their content under a transparent title bar
/// (`fullSizeContentView`), so the band is SwiftUI content (the sidebar's top row, the panel gutter, the editor tab
/// strip): AppKit's own title-bar double click did not reach it (hosted control H22, 2026-12-09: no point of the band
/// zoomed, in any window).
///
/// A plain double click whose point lies in the band and on empty space (`TitlebarDoubleClickTarget`: the window's own
/// hit test finds a window-drag view or bare title-bar chrome; buttons, tabs, pills, fields keep their own clicks) runs
/// the action read at that click
/// (`TitlebarDoubleClickAction`) and is consumed, so AppKit never runs the action a second time. Every other event goes
/// on unchanged. Full screen, sheets and panels are left alone. Installed by `KiteApp` once a window appears and
/// removed when the app terminates (`KiteAppDelegate`), as `DoubleShiftMonitor`.
@MainActor
final class TitlebarDoubleClickMonitor {
    static let eventMask: NSEvent.EventTypeMask = [.leftMouseDown]

    private let installer: any EventMonitorInstalling
    private let action: @MainActor () -> TitlebarDoubleClickAction
    /// Debug-only log lines (`TitlebarDoubleClickTrace`); nil in tests.
    private let trace: TitlebarDoubleClickTrace?
    private var token: Any?

    init(
        installer: any EventMonitorInstalling,
        trace: TitlebarDoubleClickTrace? = nil,
        action: @escaping @MainActor () -> TitlebarDoubleClickAction
    ) {
        self.installer = installer
        self.trace = trace
        self.action = action
    }

    var isInstalled: Bool {
        token != nil
    }

    /// Installs the monitor (once; a second call does nothing).
    func install() {
        guard token == nil else {
            return
        }
        token = installer.addLocalMonitor(matching: Self.eventMask) { [weak self] event in
            let isHandled = MainActor.assumeIsolated {
                self?.handle(event) ?? false
            }
            return isHandled ? nil : event
        }
    }

    func remove() {
        guard let token else {
            return
        }
        installer.removeMonitor(token)
        self.token = nil
    }

    /// Whether the event was a double click on the empty band, handled here (the monitor then consumes it).
    func handle(_ event: NSEvent) -> Bool {
        guard event.type == .leftMouseDown,
              TitlebarDoubleClickTarget.isPlainDoubleClick(clickCount: event.clickCount, modifiers: event.modifierFlags)
        else {
            return false
        }
        guard let window = event.window else {
            trace?.click(event, hit: "no window", raw: nil, action: nil, handled: false)
            return false
        }
        let place = bandPlace(event.locationInWindow, in: window)
        guard place.isEmptyBand else {
            trace?.click(event, hit: place.detail, raw: nil, action: nil, handled: false)
            return false
        }
        let current = action()
        trace?.click(
            event, hit: place.detail, raw: trace == nil ? nil : TitlebarDoubleClickAction.systemRawValue(),
            action: current, handled: true
        )
        if let trace {
            trace.performing(current) { perform(current, on: window) }
        } else {
            perform(current, on: window)
        }
        return true
    }

    /// Whether `point` lies on the empty band, and what was found there (for the Debug trace only).
    private func bandPlace(_ point: NSPoint, in window: NSWindow) -> (isEmptyBand: Bool, detail: String) {
        guard window.styleMask.contains(.titled), !window.styleMask.contains(.fullScreen), !(window is NSPanel),
              window.attachedSheet == nil, let contentView = window.contentView
        else {
            return (false, "untitled, full screen, panel or sheet")
        }
        let titlebarHeight = contentView.bounds.height - window.contentLayoutRect.height
        guard titlebarHeight > 0 else {
            return (false, "no title bar") // No title bar over the content.
        }
        let band = TitlebarDoubleClickTarget.bandHeight(
            titlebarHeight: titlebarHeight,
            hasToolbar: window.toolbar != nil
        )
        let bandDetail = "title bar \(Int(titlebarHeight)) band \(Int(band))"
        guard TitlebarDoubleClickTarget.isInBand(distanceFromTop: window.frame.height - point.y, bandHeight: band)
        else {
            return (false, "\(bandDetail), below the band")
        }
        let hit = Self.hit(at: point, in: window)
        let view = Self.hitViewName(at: point, in: window)
        let detail = "\(bandDetail), view \(view) drag \(hit.isDragArea) content \(hit.isInContent) control \(hit.isInControl)"
        return (TitlebarDoubleClickTarget.isEmpty(hit), detail)
    }

    /// The class name of the view the window's hit test finds (Debug trace only).
    private static func hitViewName(at point: NSPoint, in window: NSWindow) -> String {
        let root = window.contentView?.superview ?? window.contentView
        guard let root, let view = root.hitTest(root.convert(point, from: nil)) else {
            return "none"
        }
        return String(describing: type(of: view))
    }

    /// What the window's hit test finds at `point` (window coordinates): the view AppKit would give the click to.
    static func hit(at point: NSPoint, in window: NSWindow) -> TitlebarDoubleClickTarget.Hit {
        let root = window.contentView?.superview ?? window.contentView
        guard let root, let view = root.hitTest(root.convert(point, from: nil)) else {
            return .init(isDragArea: false, isInContent: false, isInControl: true) // Nothing there: leave it alone.
        }
        var isInControl = false
        var ancestor: NSView? = view
        while let current = ancestor, !isInControl {
            isInControl = current is NSControl
            ancestor = current.superview
        }
        let isInContent = window.contentView.map { view.isDescendant(of: $0) } ?? false
        return .init(isDragArea: view is WindowDragView, isInContent: isInContent, isInControl: isInControl)
    }

    private func perform(_ action: TitlebarDoubleClickAction, on window: NSWindow) {
        switch action {
        case .zoom where window.styleMask.contains(.resizable): window.zoom(nil)
        case .minimize where window.styleMask.contains(.miniaturizable): window.miniaturize(nil)
        case .zoom, .minimize, .none: break // A fixed-size window does not zoom, as with a real title bar.
        }
    }
}

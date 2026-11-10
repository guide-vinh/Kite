import AppKit
import QuartzCore
import TerminalCore
@testable import TerminalKit
import Testing

/// Terminal tabs as the app hosts them (brief T17-mem): one window that is never ordered on screen, made key or
/// activated; its content view holds one plain container `NSView` per tab, each holding one grid view over its own
/// engine; the selected tab's container is shown and the others are `isHidden = true` (like
/// `TerminalHostContainerView`). Drawn by AppKit's own display cycle, like `RealCycleHost`.
@MainActor
final class TabbedRealCycleHost {
    let window: NSWindow
    let containers: [NSView]
    let engines: [TerminalEngine]
    let views: [TerminalGridView]

    /// - Parameter scale: the backing scale every view uses (the view's seam).
    init(tabs: Int, columns: Int, rows: Int, scale: CGFloat, variant: KiteSkyTheme.Variant = .dark) throws {
        _ = NSApplication.shared
        window = NSWindow(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let content = NSView(frame: .zero)
        window.contentView = content
        var containers: [NSView] = [], engines: [TerminalEngine] = [], views: [TerminalGridView] = []
        for _ in 0 ..< tabs {
            let engine = TerminalEngine(columns: columns, rows: rows)
            let view = try TerminalGridView(
                engine: engine,
                fontName: TerminalTestSupport.missingFontName,
                fontSize: RenderTestSupport.fontSize,
                theme: KiteSkyTheme.theme(variant),
                logger: TerminalTestSupport.logger,
                reduceMotion: { true },
                workspaceNotifications: NotificationCenter()
            )
            ScrollerStylePin.pin(view)
            view.backingScale = { _ in scale }
            view.isWindowVisible = { _ in true } // stands for a window on screen
            let container = NSView(frame: .zero)
            container.autoresizingMask = [.width, .height]
            view.autoresizingMask = [.width, .height]
            container.addSubview(view)
            content.addSubview(container)
            view.viewDidChangeBackingProperties()
            containers.append(container)
            engines.append(engine)
            views.append(view)
        }
        self.containers = containers
        self.engines = engines
        self.views = views
        try resize(columns: columns, rows: rows)
    }

    private func resize(columns: Int, rows: Int) throws {
        let metrics = try #require(views.first).renderer.metrics
        let size = CGSize(width: CGFloat(columns) * metrics.cellWidth, height: CGFloat(rows) * metrics.cellHeight)
        window.setContentSize(size)
        for (container, view) in zip(containers, views) {
            container.frame = CGRect(origin: .zero, size: size)
            view.frame = container.bounds
        }
    }

    /// Shows tab `index`'s container and hides the others, as the app does when a tab is selected.
    func select(_ index: Int) {
        for (tab, container) in containers.enumerated() {
            container.isHidden = tab != index
        }
    }

    /// Feeds `text` (UTF-8) to tab `index` and takes one frame, as the display link would.
    func feed(_ index: Int, _ text: String) {
        engines[index].feed(Array(text.utf8))
        views[index].renderNextFrame()
    }

    /// One pass of AppKit's display cycle: the window displays what is invalid and Core Animation commits.
    func displayCycle() {
        window.displayIfNeeded()
        CATransaction.flush()
    }

    /// Bytes of IOSurfaces every view's layer holds.
    var heldSurfaceBytes: Int {
        views.reduce(0) { $0 + $1.layerSurfaceBytes }
    }

    /// Runs the display cycle, then counts the pixels of tab `index`'s layer that differ from a full redraw.
    func displayAndCompare(_ index: Int) throws -> Int {
        displayCycle()
        let view = views[index]
        return try RealCycleHost.snapshot(of: view).differingPixelCount(from: RealCycleHost.fullRedraw(of: view))
    }

    /// Drops the window's content (stops the blink timers, releases the views' stores).
    func close() {
        window.contentView = nil
    }
}

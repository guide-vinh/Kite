import AppKit
import SwiftUI

/// Shows a rail tile's hover hint in a borderless, non-activating child panel of the tile's window (report R1): it
/// ignores the mouse and can never become key, so it never takes a click, the keyboard or the pointer, and it sits
/// `Layout.projectRailHintGap` after the tile's trailing edge, top-aligned with the tile (spec §1), so it never
/// covers a tile. An `NSPopover` (SwiftUI's `.popover`) instead took key, and the next click outside it only closed
/// it: the click on a tile was lost. One presenter per tile (`ProjectRailHintAnchor`'s coordinator).
@MainActor
final class ProjectRailHintPresenter {
    /// The panel's identifier (tests find the hint window by it).
    static let panelIdentifier = NSUserInterfaceItemIdentifier("projectRail.hint")

    private var panel: NSPanel?
    private var host: NSHostingView<AnyView>?

    var isShown: Bool {
        panel?.isVisible ?? false
    }

    /// Shows `content` beside `anchor` (the tile), or updates it when already shown.
    func show(_ content: AnyView, beside anchor: NSView, gap: CGFloat) {
        guard let window = anchor.window else {
            return
        }
        let panel = panel ?? makePanel()
        let host = host ?? NSHostingView(rootView: content)
        host.rootView = content
        panel.contentView = host
        panel.appearance = window.effectiveAppearance
        let size = host.fittingSize
        let tile = window.convertToScreen(anchor.convert(anchor.bounds, to: nil))
        var origin = NSPoint(x: tile.maxX + gap, y: tile.maxY - size.height)
        if let visible = (window.screen ?? NSScreen.main)?.visibleFrame {
            origin.y = min(max(origin.y, visible.minY), visible.maxY - size.height)
        }
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        if panel.parent !== window {
            panel.parent?.removeChildWindow(panel)
            window.addChildWindow(panel, ordered: .above)
        }
        panel.orderFront(nil)
        self.panel = panel
        self.host = host
    }

    func hide() {
        guard let panel else {
            return
        }
        panel.parent?.removeChildWindow(panel)
        panel.orderOut(nil)
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true
        )
        panel.identifier = Self.panelIdentifier
        panel.isReleasedWhenClosed = false
        panel.ignoresMouseEvents = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.animationBehavior = .none
        panel.collectionBehavior = [.transient, .ignoresCycle, .fullScreenAuxiliary]
        return panel
    }
}

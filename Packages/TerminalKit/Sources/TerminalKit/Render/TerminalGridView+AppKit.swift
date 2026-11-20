import AppKit
import CoreKit
import os

/// The theme convenience initializer and the AppKit overrides that read no private state (moved out of the class
/// file to keep it under the size limit, CLAUDE.md §3).
extension TerminalGridView {
    /// - Parameters:
    ///   - reduceMotion: whether Reduce Motion is on; re-read when `workspaceNotifications` posts
    ///     `accessibilityDisplayOptionsDidChangeNotification`.
    ///   - pasteboard: where `paste(_:)` reads text and `copy(_:)` writes it.
    ///   - pasteConfirmer: asks before a multi-line paste and reports one over the size cap.
    ///   - linkHandler: opens ⌘-clicked links; nil: a `WorkspaceTerminalLinkHandler` (never launches a file).
    convenience init(
        engine: TerminalEngine,
        fontName: String,
        fontSize: Double,
        theme: TerminalTheme,
        logger: Logger,
        reduceMotion: @escaping @MainActor () -> Bool = { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion },
        workspaceNotifications: NotificationCenter = NSWorkspace.shared.notificationCenter,
        pasteboard: NSPasteboard = .general,
        pasteConfirmer: any TerminalPasteConfirming = AlertPasteConfirmer(),
        linkHandler: (any TerminalLinkHandling)? = nil
    ) {
        self.init(
            engine: engine, fontName: fontName, fontSize: fontSize, colors: TerminalRenderColors(theme: theme),
            logger: logger, reduceMotion: reduceMotion, workspaceNotifications: workspaceNotifications,
            pasteboard: pasteboard, pasteConfirmer: pasteConfirmer, linkHandler: linkHandler
        )
    }

    override var isFlipped: Bool {
        true
    }

    override var isOpaque: Bool {
        true
    }

    override var acceptsFirstResponder: Bool {
        true
    }

    /// Copies `dirtyRect` from the backing store when it can serve the context (`+Backing`), else draws it directly.
    /// AppKit's display cycle does not come here: it calls `updateLayer()` (`+Layer`).
    override func draw(_ dirtyRect: NSRect) {
        flushViewportScroll()
        guard let context = NSGraphicsContext.current?.cgContext, !drawFromBackingStore(dirtyRect, in: context) else {
            return
        }
        backing.lastPath = .direct(rows: renderer.rowRange(intersecting: dirtyRect, rowCount: drawnRows.count))
        renderer.draw(
            rows: drawnRows, in: context, clip: dirtyRect, cursor: contentCursor, markedText: drawnMarkedText,
            selection: selectionDrawState, overlay: overlayDrawState
        )
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        onEffectiveAppearanceChange?()
    }
}

import AppKit
import CoreKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Builders shared by the renderer tests. Fonts resolve from a missing name, so every host draws with the monospaced
/// system font (no host font dependency).
@MainActor
enum RenderTestSupport {
    nonisolated static let fontSize: Double = 13
    nonisolated static let scales: [CGFloat] = [1, 2]
    /// DECSCUSR (`CSI Ps SP q`) parameters.
    nonisolated static let blinkingBlock = 1
    nonisolated static let steadyBlock = 2
    nonisolated static let steadyUnderline = 4
    nonisolated static let blinkingBar = 5

    static func fonts(size: Double = fontSize) -> TerminalFontSet {
        TerminalFontResolver.fontSet(
            name: TerminalTestSupport.missingFontName, size: size, logger: TerminalTestSupport.logger
        )
    }

    static func renderer(
        scale: CGFloat, variant: KiteSkyTheme.Variant = .light, size: Double = fontSize
    ) throws -> TerminalGridRenderer {
        try TerminalGridRenderer(
            fonts: fonts(size: size), scale: scale, colors: TerminalRenderColors(theme: KiteSkyTheme.theme(variant))
        )
    }

    /// The rows of a `columns` × `rows` screen after `text` (UTF-8) is fed.
    static func renderRows(_ text: String, columns: Int, rows: Int) -> [TerminalRenderRow] {
        let engine = TerminalEngine(columns: columns, rows: rows)
        engine.feed(Array(text.utf8))
        return engine.takeFrame().renderRows
    }

    /// A canvas exactly the size of the grid, with `rows` drawn in full.
    static func draw(
        _ rows: [TerminalRenderRow], columns: Int, renderer: TerminalGridRenderer,
        cursor: TerminalCursorDrawState? = nil
    ) throws -> OffscreenCanvas {
        let size = CGSize(
            width: CGFloat(columns) * renderer.metrics.cellWidth,
            height: CGFloat(rows.count) * renderer.metrics.cellHeight
        )
        let canvas = try OffscreenCanvas(size: size, scale: renderer.metrics.scale)
        renderer.draw(rows: rows, in: canvas.context, clip: CGRect(origin: .zero, size: size), cursor: cursor)
        return canvas
    }

    /// A grid view over `engine`, sized `size`, with Reduce Motion reported as `reduceMotion`.
    static func view(
        engine: TerminalEngine, size: CGSize, reduceMotion: Bool = false, notifications: NotificationCenter = .init()
    ) throws -> TerminalGridView {
        let view = try TerminalGridView(
            engine: engine,
            fontName: TerminalTestSupport.missingFontName,
            fontSize: fontSize,
            theme: KiteSkyTheme.theme(.light),
            logger: TerminalTestSupport.logger,
            reduceMotion: { reduceMotion },
            workspaceNotifications: notifications
        )
        ScrollerStylePin.pin(view)
        view.setFrameSize(size)
        return view
    }
}

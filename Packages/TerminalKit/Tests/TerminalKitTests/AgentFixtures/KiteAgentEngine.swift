import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// The Kite engine for the agent fixtures: a `TerminalEngine` and its real `TerminalGridView` (the session's view,
/// without a pty), in a window of fixed scale that stands for one on screen. Output is fed to the engine and the
/// view takes the frame, as the display link does; replies are taken from the engine (the session's pump would
/// write them to the pty), and the view's input (wheel arrows) is collected from `onInput`. The report colours are
/// the renderer's, as `KiteTerminalSession` sets them.
@MainActor
final class KiteAgentEngine: AgentTestEngine {
    static let scale: CGFloat = 2

    let kind = AgentEngineKind.kite
    let engine: TerminalEngine
    let gridView: TerminalGridView
    let window: FixedScaleWindow
    private var sent: [UInt8] = []

    var view: NSView {
        gridView
    }

    init(size: AgentEngineSize, variant: KiteSkyTheme.Variant, fontName: String) throws {
        _ = NSApplication.shared
        let columns = size.columns, rows = size.rows
        engine = TerminalEngine(
            columns: columns, rows: rows, scrollbackLines: size.scrollbackLines ?? TerminalDefaults.scrollbackLines
        )
        gridView = try TerminalGridView(
            engine: engine,
            fontName: fontName,
            fontSize: AgentEngines.fontSize,
            theme: KiteSkyTheme.theme(variant),
            logger: TerminalTestSupport.logger,
            reduceMotion: { true },
            workspaceNotifications: NotificationCenter()
        )
        ScrollerStylePin.pin(gridView)
        window = FixedScaleWindow(scale: Self.scale, size: TerminalInputHarness.frame.size)
        window.appearance = NSAppearance(named: variant == .dark ? .darkAqua : .aqua)
        gridView.isWindowVisible = { _ in true }
        window.contentView = gridView
        let metrics = gridView.renderer.metrics
        window.setContentSize(NSSize(
            width: CGFloat(columns) * metrics.cellWidth, height: CGFloat(rows) * metrics.cellHeight
        ))
        window.makeFirstResponder(gridView)
        engine.setReportColors(gridView.renderer.colors.reportColors)
        gridView.onInput = { [weak self] bytes in
            self?.sent += bytes
        }
        gridView.renderNextFrame()
        let grid = engine.gridSize
        try #require(grid.columns == columns && grid.rows == rows, "\(grid.columns) × \(grid.rows)")
    }

    func output(_ bytes: [UInt8]) {
        engine.feed(bytes)
        gridView.renderNextFrame()
    }

    func takeSent() -> [UInt8] {
        let replies = engine.takeReplies()
        defer { sent = [] }
        return sent + replies
    }

    private var reader: TerminalBufferReader {
        engine.withState { TerminalBufferReader(screen: $0.emulator.screen) }
    }

    private static func text(of line: TerminalBufferLine?) -> String {
        guard let line else {
            return ""
        }
        return AgentEngines.trimmed(cells(of: line).joined())
    }

    private static func cells(of line: TerminalBufferLine) -> [String] {
        (0 ..< line.columns).map { column in
            line.width(at: column) == .wideTail ? "" : String(String.UnicodeScalarView(line.characters(at: column)))
        }
    }

    var screenRows: [String] {
        let reader = reader
        return (0 ..< engine.gridSize.rows).map { Self.text(of: reader.line(reader.screenFirstLine + $0)) }
    }

    var scrollbackRows: [String] {
        let reader = reader
        return (reader.firstLineNumber ..< reader.screenFirstLine).map { Self.text(of: reader.line($0)) }
    }

    var isAlternateScreen: Bool {
        reader.isAlternateScreen
    }

    var cursor: (row: Int, column: Int) {
        let position = engine.withState { $0.emulator.screen.cursor }
        return (position.row, position.column)
    }

    func cells(row: Int) -> [String] {
        let reader = reader
        return reader.line(reader.screenFirstLine + row).map(Self.cells(of:)) ?? []
    }

    func style(row: Int, column: Int) -> AgentCellStyle {
        let style = engine.withState { $0.emulator.style(atRow: row, column: column) }
        let attributes = style.attributes
        let foreground: ReplayColor = switch style.foreground {
        case .default: .default
        case let .indexed(index): .indexed(index)
        case let .rgb(red, green, blue): .rgb(red: red, green: green, blue: blue)
        }
        return AgentCellStyle(
            bold: attributes.contains(.bold), dim: attributes.contains(.dim), italic: attributes.contains(.italic),
            strikethrough: attributes.contains(.strikethrough), underline: style.underline.rawValue,
            foreground: foreground
        )
    }

    var topVisibleRow: String {
        guard let row = gridView.drawnRows.first else {
            return ""
        }
        return AgentEngines.trimmed(GridMouseHarness.text(of: row))
    }

    var cellSize: CGSize {
        let metrics = gridView.renderer.metrics
        return CGSize(width: metrics.cellWidth, height: metrics.cellHeight)
    }

    func snapshot() throws -> NSBitmapImageRep {
        let rep = try #require(gridView.bitmapImageRepForCachingDisplay(in: gridView.bounds))
        gridView.cacheDisplay(in: gridView.bounds, to: rep)
        return rep
    }
}

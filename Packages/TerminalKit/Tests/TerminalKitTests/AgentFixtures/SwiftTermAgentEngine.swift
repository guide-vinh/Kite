import AppKit
import SwiftTerm
import TerminalCore
@testable import TerminalKit
import Testing

/// The SwiftTerm engine for the agent fixtures: the real session view (`KiteTerminalView`), never started, in a
/// window of fixed scale. Output goes through `dataReceived` (the pty path, with the kitty keyboard filter); the
/// session's delegate proxy forwards what the view sends to a spy. Public SwiftTerm API only.
@MainActor
final class SwiftTermAgentEngine: AgentTestEngine {
    static let scale: CGFloat = 2

    let kind = AgentEngineKind.swiftTerm
    let session: SwiftTermSession
    let window: FixedScaleWindow
    private let spy = SpyTerminalDelegate()
    private var sentOffset = 0

    var terminalView: KiteTerminalView {
        session.terminalView
    }

    var view: NSView {
        terminalView
    }

    var terminal: SwiftTerm.Terminal {
        terminalView.getTerminal()
    }

    init(size: AgentEngineSize, variant: KiteSkyTheme.Variant, fontName: String) throws {
        _ = NSApplication.shared
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory, shell: TerminalTestSupport.systemShell()
        )
        session = TerminalTestSupport.makeSession(configuration)
        session.delegateProxy.target = spy
        try session.apply(theme: KiteSkyTheme.theme(variant))
        window = FixedScaleWindow(scale: Self.scale, size: TerminalInputHarness.frame.size)
        window.appearance = NSAppearance(named: variant == .dark ? .darkAqua : .aqua)
        window.contentView = terminalView
        session.apply(fontName: fontName, size: AgentEngines.fontSize)
        terminalView.resize(cols: size.columns, rows: size.rows)
        window.setContentSize(terminalView.getOptimalFrameSize().size)
        window.makeFirstResponder(terminalView)
        // As the app does (`SwiftTermSessionProvider` with the Settings length); the default when no length is given.
        let lines = size.scrollbackLines ?? TerminalDefaults.scrollbackLines
        session.followScrollback(TerminalScrollbackLength(lines: lines))
        try #require(terminal.cols == size.columns && terminal.rows == size.rows, "\(terminal.cols) × \(terminal.rows)")
    }

    func output(_ bytes: [UInt8]) {
        terminalView.dataReceived(slice: bytes[...])
    }

    func takeSent() -> [UInt8] {
        let sent = Array(spy.sentBytes[sentOffset...])
        sentOffset = spy.sentBytes.count
        return sent
    }

    /// Every line of the buffer shown now (`getBufferAsData`: scrollback, then the screen).
    private func bufferLines(_ kind: SwiftTerm.Terminal.BufferKind) -> [String] {
        let text = String(decoding: terminal.getBufferAsData(kind: kind), as: UTF8.self)
        var lines = text.components(separatedBy: "\n")
        if lines.last == "" {
            lines.removeLast()
        }
        return lines.map(AgentEngines.trimmed)
    }

    var screenRows: [String] {
        let top = screenTop
        return (0 ..< terminal.rows).map { row in
            AgentEngines.trimmed(cells(of: terminal.getScrollInvariantLine(row: top + row)).joined())
        }
    }

    /// The buffer line of the screen's first row (counting from the oldest line kept, as `getScrollInvariantLine`).
    private var screenTop: Int {
        terminal.buffer.totalLinesTrimmed + bufferLines(.active).count - terminal.rows
    }

    var scrollbackRows: [String] {
        let lines = bufferLines(.normal)
        return Array(lines.prefix(max(0, lines.count - terminal.rows)))
    }

    var isAlternateScreen: Bool {
        terminal.isCurrentBufferAlternate
    }

    var cursor: (row: Int, column: Int) {
        let location = terminal.getCursorLocation()
        return (location.y, min(location.x, terminal.cols - 1))
    }

    func cells(row: Int) -> [String] {
        cells(of: terminal.getScrollInvariantLine(row: screenTop + row))
    }

    private func cells(of line: BufferLine?) -> [String] {
        guard let line else {
            return []
        }
        return (0 ..< min(terminal.cols, line.count)).map { column in
            let cell = line[column]
            if column > 0, cell.width == 0, line[column - 1].width == 2 {
                return ""
            }
            let character = terminal.getCharacter(for: cell)
            return character == "\u{0}" ? " " : String(character)
        }
    }

    func style(row: Int, column: Int) -> AgentCellStyle {
        guard let line = terminal.getScrollInvariantLine(row: screenTop + row), column < line.count else {
            return AgentCellStyle()
        }
        return Self.style(line[column].attribute)
    }

    private static func style(_ attribute: Attribute) -> AgentCellStyle {
        let style = attribute.style
        let foreground: ReplayColor = switch attribute.fg {
        case let .ansi256(code): .indexed(code)
        case let .trueColor(red, green, blue): .rgb(red: red, green: green, blue: blue)
        case .defaultColor, .defaultInvertedColor: .default
        }
        return AgentCellStyle(
            bold: style.contains(.bold), dim: style.contains(.dim), italic: style.contains(.italic),
            strikethrough: style.contains(.crossedOut),
            underline: attribute.underlineStyle == .none && style.contains(.underline)
                ? 1 : attribute.underlineStyle.rawValue,
            foreground: foreground
        )
    }

    var topVisibleRow: String {
        AgentEngines.trimmed(cells(of: terminal.getLine(row: 0)).joined())
    }

    var cellSize: CGSize {
        let frame = terminalView.getOptimalFrameSize()
        return CGSize(width: terminalView.currentCellWidth, height: frame.height / CGFloat(terminal.rows))
    }

    /// SwiftTerm paints its background through its layer, which `cacheDisplay` leaves out (transparent): the view's
    /// own drawing is laid over a bitmap filled with its background colour.
    func snapshot() throws -> NSBitmapImageRep {
        let bounds = terminalView.bounds
        let text = try #require(terminalView.bitmapImageRepForCachingDisplay(in: bounds))
        terminalView.cacheDisplay(in: bounds, to: text)
        let rep = try #require(terminalView.bitmapImageRepForCachingDisplay(in: bounds))
        let context = try #require(NSGraphicsContext(bitmapImageRep: rep))
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = context
        terminalView.nativeBackgroundColor.setFill()
        bounds.fill()
        text.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: false, hints: nil)
        context.flushGraphics()
        return rep
    }
}

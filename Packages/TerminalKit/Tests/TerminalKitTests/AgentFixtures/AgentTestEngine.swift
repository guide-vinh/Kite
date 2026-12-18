import AppKit
import CoreGraphics
import Testing

/// The engine the agent fixtures run on (step 50 X1b). One case since TE-MIG-05; it stays
/// as the engine part of `AgentKnownIssues.Key` and of the fixture reports.
enum AgentEngineKind: String, CaseIterable, Sendable {
    case kite
}

/// A cell's attributes as the agent checks read them. `underline` is the raw value of the engine's underline style
/// (none, single, double, curly, dotted, dashed as 0 … 5).
struct AgentCellStyle: Equatable, Sendable {
    static let curlyUnderline: UInt8 = 3

    var bold = false
    var dim = false
    var italic = false
    var strikethrough = false
    var underline: UInt8 = 0
    var foreground = ReplayColor.default
}

/// One engine under test: its real view in a window that is never shown, sized `columns` × `rows`, with Kite Sky
/// colours. Output goes in the way the app feeds it (`TerminalEngine.feed` and a frame taken); what the terminal would
/// write to the pty
/// (replies, wheel arrows) is collected instead.
@MainActor
protocol AgentTestEngine: AnyObject {
    var kind: AgentEngineKind { get }
    var view: NSView { get }
    /// Program output.
    func output(_ bytes: [UInt8])
    /// The bytes the terminal wrote towards the program since the last call.
    func takeSent() -> [UInt8]
    /// The active screen, one string per row, trailing blanks removed.
    var screenRows: [String] { get }
    /// The normal screen's scrollback, oldest first, trailing blanks removed.
    var scrollbackRows: [String] { get }
    var isAlternateScreen: Bool { get }
    /// 0-based.
    var cursor: (row: Int, column: Int) { get }
    /// The scalars of each cell of a screen row (a wide character's tail cell is empty).
    func cells(row: Int) -> [String]
    func style(row: Int, column: Int) -> AgentCellStyle
    /// The text of the top row the view shows (differs from the screen's when scrolled up).
    var topVisibleRow: String { get }
    /// The cell size in points.
    var cellSize: CGSize { get }
    /// Draws the whole view into a bitmap at the window's scale.
    func snapshot() throws -> NSBitmapImageRep
}

extension AgentTestEngine {
    func output(_ text: String) {
        output(Array(text.utf8))
    }

    func output(chunks: [[UInt8]]) {
        for chunk in chunks {
            output(chunk)
        }
    }
}

/// The grid of an engine under test; `scrollbackLines` nil gives `TerminalDefaults.scrollbackLines`.
struct AgentEngineSize: Sendable {
    let columns: Int
    let rows: Int
    let scrollbackLines: Int?
}

enum AgentEngines {
    static let fontSize: Double = 13
    static let menloFontName = "Menlo-Regular"

    @MainActor
    static func make(
        _ kind: AgentEngineKind,
        columns: Int = ClaudeStyleFixture.columns,
        rows: Int = ClaudeStyleFixture.rows,
        variant: KiteSkyTheme.Variant = .light,
        fontName: String = TerminalTestSupport.missingFontName,
        scrollbackLines: Int? = nil
    ) throws -> any AgentTestEngine {
        let size = AgentEngineSize(columns: columns, rows: rows, scrollbackLines: scrollbackLines)
        return switch kind {
        case .kite:
            try KiteAgentEngine(size: size, variant: variant, fontName: fontName)
        }
    }

    /// One scroll-wheel notch of a mouse (line units, not precise), up for positive `lines`.
    @MainActor
    static func wheel(_ view: NSView, lines: Int32) throws {
        let cgEvent = try #require(CGEvent(
            scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: lines, wheel2: 0, wheel3: 0
        ))
        let event = try #require(NSEvent(cgEvent: cgEvent))
        view.scrollWheel(with: event)
    }

    static func trimmed(_ text: String) -> String {
        ReplayText.trimmingTrailingSpaces(text.replacingOccurrences(of: "\u{0}", with: " "))
    }
}

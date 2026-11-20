import CoreKit
@testable import TerminalKit
import Testing

/// The scrollback keys (KX-03) on both engines' real views (`TerminalGridView.moveViewport`, the SwiftTerm view's
/// `KiteTerminalView.moveViewport` over SwiftTerm's public scroll API), as the sessions call them: 100 numbered lines
/// on 40 × 10, so the screen shows `line 90` … `line 99`. A page is 9 lines on both; nothing is ever sent to the
/// program, and the alternate screen moves nothing.
@MainActor
struct ScrollbackKeysEngineTests {
    private static let rows = 10
    private static let lineCount = 100

    private static func engine(_ kind: AgentEngineKind) throws -> any AgentTestEngine {
        let engine = try AgentEngines.make(kind, columns: 40, rows: rows)
        engine.output((0 ..< lineCount).map { "line \($0)" }.joined(separator: "\r\n"))
        try #require(engine.topVisibleRow == "line 90", "\(kind): the screen shows the last 10 lines")
        return engine
    }

    private static func move(_ engine: any AgentTestEngine, _ move: TerminalScrollbackMove) throws -> Bool {
        switch engine.kind {
        case .swiftTerm: try #require(engine.view as? KiteTerminalView).moveViewport(move)
        case .kite: try #require(engine.view as? TerminalGridView).moveViewport(move)
        }
    }

    private static func canMove(_ engine: any AgentTestEngine) throws -> Bool {
        switch engine.kind {
        case .swiftTerm: try #require(engine.view as? KiteTerminalView).canMoveViewport
        case .kite: try #require(engine.view as? TerminalGridView).canMoveViewport
        }
    }

    @Test(arguments: AgentEngineKind.allCases)
    func pagesClampAtTheTopAndAtLive(kind: AgentEngineKind) throws {
        let engine = try Self.engine(kind)
        #expect(try Self.canMove(engine))
        #expect(try !Self.move(engine, .pageDown), "\(kind): live, nothing below")
        #expect(try !Self.move(engine, .bottom))
        let expectedTops = ["line 81", "line 72", "line 63"]
        for expected in expectedTops {
            #expect(try Self.move(engine, .pageUp))
            #expect(engine.topVisibleRow == expected, "\(kind)")
        }
        #expect(try Self.move(engine, .pageDown))
        #expect(engine.topVisibleRow == "line 72", "\(kind)")
        for _ in 0 ..< Self.lineCount {
            _ = try Self.move(engine, .pageUp) // Up to the oldest line; the result is checked below.
        }
        #expect(engine.topVisibleRow == "line 0", "\(kind)")
        #expect(try !Self.move(engine, .pageUp), "\(kind): at the oldest line nothing moves")
        #expect(try Self.move(engine, .pageDown))
        #expect(engine.topVisibleRow == "line 9", "\(kind)")
        #expect(engine.takeSent().isEmpty, "\(kind): nothing reached the program")
    }

    @Test(arguments: AgentEngineKind.allCases)
    func topAndBottom(kind: AgentEngineKind) throws {
        let engine = try Self.engine(kind)
        #expect(try Self.move(engine, .top))
        #expect(engine.topVisibleRow == "line 0", "\(kind)")
        #expect(try !Self.move(engine, .top), "\(kind): already at the top")
        #expect(try Self.move(engine, .bottom))
        #expect(engine.topVisibleRow == "line 90", "\(kind)")
        #expect(try !Self.move(engine, .bottom))
        #expect(engine.takeSent().isEmpty, "\(kind)")
    }

    @Test(arguments: AgentEngineKind.allCases)
    func aPagedUpViewKeepsItsTopLineWhileOutputArrives(kind: AgentEngineKind) throws {
        let engine = try Self.engine(kind)
        #expect(try Self.move(engine, .pageUp))
        for index in Self.lineCount ..< Self.lineCount + 25 {
            engine.output("\r\nline \(index)")
            #expect(engine.topVisibleRow == "line 81", "\(kind) after line \(index)")
        }
        #expect(try Self.move(engine, .bottom))
        #expect(engine.topVisibleRow == "line 115", "\(kind): live again")
        #expect(engine.takeSent().isEmpty, "\(kind)")
    }

    @Test(arguments: AgentEngineKind.allCases)
    func theAlternateScreenMovesNothingAndSendsNothing(kind: AgentEngineKind) throws {
        let engine = try Self.engine(kind)
        engine.output("\u{1B}[?1049h\u{1B}[Hfull screen")
        #expect(engine.isAlternateScreen)
        #expect(try !Self.canMove(engine), "\(kind)")
        for move in TerminalScrollbackMove.allCases {
            #expect(try !Self.move(engine, move), "\(kind) \(move)")
            #expect(engine.topVisibleRow == "full screen", "\(kind) \(move)")
        }
        #expect(engine.takeSent().isEmpty, "\(kind): no CSI 5 ~ / 6 ~ for the program")
        engine.output("\u{1B}[?1049l")
        #expect(try Self.canMove(engine), "\(kind): the main screen is back")
        #expect(try Self.move(engine, .pageUp))
        #expect(engine.topVisibleRow == "line 81", "\(kind)")
    }
}

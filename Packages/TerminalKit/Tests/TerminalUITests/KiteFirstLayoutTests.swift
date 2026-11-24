import AppKit
import Foundation
@testable import TerminalKit
import TerminalUI
import Testing

/// Brief G1-B1, hosted: a Kite surface in a real window on the system zsh with a real PTY, started the way the
/// embed demo starts it (before SwiftUI places the view).
/// - The size zsh draws its first prompt for (`stty size` inside the prompt) is the engine grid, and so is the PTY's
///   size (`TIOCGWINSZ`).
/// - A command whose word ends in the last column (zsh then redraws the continuation row with `CR EL 0`) stays one
///   line: after a live font change it reflows as one line, as on SwiftTerm.
@MainActor
@Suite(.serialized, .enabled(if: FileManager.default.isExecutableFile(atPath: "/bin/zsh"), "needs the system zsh"))
struct KiteFirstLayoutTests {
    @Test func theFirstPromptIsDrawnForTheEngineGrid() async throws {
        let shell = try FirstLayoutZsh(prompt: "size[$(stty size)]%# ")
        defer { shell.close() }
        let session = try #require(await shell.start())
        let text = try #require(await shell.text(containing: "]%", in: session), "no first prompt")
        let prompt = try #require(Self.firstPromptSize(in: text), "prompt: \(text)")
        let grid = FirstLayoutZsh.engineGrid(of: session)
        #expect(prompt == grid, "first prompt drawn for \(prompt), engine grid \(grid)")
        #expect(FirstLayoutZsh.ptySize(of: session) == grid, "PTY size vs engine grid \(grid)")
    }

    @Test func aCommandReachingTheMarginReflowsAsOneLine() async throws {
        // The prompt leaves 5 columns: "echo" ends in the last column, its argument wraps.
        let shell = try FirstLayoutZsh(prompt: "${(l:$((COLUMNS-7))::P:)}Z> ")
        defer { shell.close() }
        let session = try #require(await shell.start())
        _ = try #require(await shell.text(containing: "PZ>", in: session), "no first prompt")
        session.typeLine("echo \"ab\"\"cd\"")
        _ = try #require(await shell.text(containing: "\nabcd", in: session), "no echo output")
        let command = "Z> echo \"ab\"\"cd\""
        let before = await FirstLayoutZsh.text(of: session)
        #expect(before.contains(command), "one line at \(FirstLayoutZsh.engineGrid(of: session)):\n\(before)")

        let columns = session.engine.gridSize.columns
        shell.enlargeFont()
        #expect(session.engine.gridSize.columns < columns, "the larger font gives fewer columns")
        let after = await FirstLayoutZsh.text(of: session)
        #expect(after.contains(command), "the command is one line after the reflow:\n\(after)")
    }

    /// "rows columns" from the first `size[rows columns]` in `text`.
    private static func firstPromptSize(in text: String) -> String? {
        guard let start = text.range(of: "size["), let end = text[start.upperBound...].firstIndex(of: "]") else {
            return nil
        }
        return String(text[start.upperBound ..< end])
    }
}

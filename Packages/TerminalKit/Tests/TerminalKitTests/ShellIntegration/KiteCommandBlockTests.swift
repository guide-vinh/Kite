import AppKit
import CoreKit
import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// Command blocks on Kite's own engine through the session (brief 49 Peer 4, FR-TERM-22/23/24/27), fed Peer 1's
/// synthetic streams (`ShellIntegrationStream`): prompt jumps and their clamp, the last output and its selection, the
/// failure marks through scrolling and a reflowing resize, Clear Terminal; and no byte ever leaves the view. The shell
/// is never started.
@MainActor
struct KiteCommandBlockTests {
    @MainActor
    private struct Fixture {
        let session: KiteTerminalSession
        let directory: URL
        let sent: SentBytes
        /// The grid's superview, as the App's host container: the failure marks are placed beside the grid in it.
        let host: NSView

        var view: TerminalGridView {
            session.gridView
        }
    }

    @MainActor
    private final class SentBytes {
        var bytes: [UInt8] = []
    }

    /// A session on 40 × 6 with `count` commands (`cmd0`… printing `out0`…, odd ones exit 1) and an idle prompt.
    private static func fixture(count: Int = 8, command: (Int) -> String = { "cmd\($0)" }) throws -> Fixture {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        let session = try KiteSessionTestSupport.makeSession(ShellIntegrationStream.configuration(in: directory))
        let nonce = try #require(session.environment["KITE_SHELL_INTEGRATION_NONCE"])
        let sent = SentBytes()
        session.gridView.onInput = { sent.bytes += $0 }
        let host = NSView()
        host.addSubview(session.gridView)
        session.engine.resize(columns: 40, rows: 6)
        var stream = ""
        for index in 0 ..< count {
            stream += ShellIntegrationStream.promptStart + ShellIntegrationStream.command(
                command(index), nonce: nonce, output: ["out\(index)"], exit: index % 2
            )
        }
        session.engine.feed(ShellIntegrationStream.bytes(stream + ShellIntegrationStream.promptStart + "% "))
        session.applyHostChanges()
        session.gridView.renderNextFrame()
        return Fixture(session: session, directory: directory, sent: sent, host: host)
    }

    private static func finish(_ fixture: Fixture) {
        #expect(fixture.sent.bytes.isEmpty, "nothing was written towards the shell")
        #expect(fixture.session.engine.takeReplies().isEmpty)
        try? FileManager.default.removeItem(at: fixture.directory) // test cleanup; failure is harmless
    }

    @Test func previousPromptWalksUpToTheFirstPrompt() throws {
        let fixture = try Self.fixture()
        defer { Self.finish(fixture) }
        #expect(fixture.session.hasPromptMarks)
        #expect(fixture.session.shellPromptRecords().map(\.promptLine) == [0, 2, 4, 6, 8, 10, 12, 14, 16])
        #expect(fixture.view.viewport.topLine == 11) // 17 lines on 6 rows
        var tops: [Int] = []
        while fixture.session.jumpToPrompt(.previous) {
            tops.append(fixture.view.viewport.topLine)
        }
        #expect(tops == [10, 8, 6, 4, 2, 0])
    }

    @Test func nextPromptWalksDownAndStopsAtTheLiveBottom() throws {
        let fixture = try Self.fixture()
        defer { Self.finish(fixture) }
        fixture.view.scrollViewport(by: 11)
        #expect(fixture.view.viewport.topLine == 0)
        var tops: [Int] = []
        while fixture.session.jumpToPrompt(.next) {
            tops.append(fixture.view.viewport.topLine)
        }
        #expect(tops == [2, 4, 6, 8, 10, 11]) // prompt 12 cannot be the top row: the view clamps at the bottom
        #expect(fixture.view.viewport.isAtBottom)
    }

    @Test func lastOutputIsTheLastCommandsAndSelectingItSelectsItsRow() throws {
        let fixture = try Self.fixture()
        defer { Self.finish(fixture) }
        #expect(fixture.session.lastCommandOutput() == "out7")
        fixture.view.scrollViewport(by: 11)
        #expect(fixture.session.selectLastCommandOutput())
        let selection = try #require(fixture.view.selection)
        #expect(selection.start == TerminalTextPosition(line: 15, column: 0))
        #expect(selection.end == TerminalTextPosition(line: 15, column: 40))
        #expect(fixture.view.viewport.isAtBottom, "the output was out of view: it was scrolled in")
    }

    @Test func failureMarksShowTheFailedPromptsInView() throws {
        let fixture = try Self.fixture()
        defer { Self.finish(fixture) }
        // Bottom: lines 11 … 16; prompt 14 (cmd7, exit 1) is view row 3.
        #expect(fixture.view.failureMarkView.marks == [TerminalFailureMarkView.Mark(row: 3, exitStatus: 1)])
        fixture.view.scrollViewport(by: 11)
        // Top: lines 0 … 5; prompt 2 (cmd1) is row 2. Prompts 0 and 4 exited 0: no mark.
        #expect(fixture.view.failureMarkView.marks == [TerminalFailureMarkView.Mark(row: 2, exitStatus: 1)])
        let marks = fixture.view.failureMarkView
        #expect(marks.toolTip(at: CGPoint(x: 1, y: 2.5 * marks.rowHeight)) == TerminalBlockStrings.failureTooltip(
            exitStatus: 1
        ))
        #expect(marks.toolTip(at: CGPoint(x: 1, y: 0.5 * marks.rowHeight)) == nil)
        #expect(marks.superview === fixture.host)
        #expect(marks.frame.maxX == fixture.view.frame.minX, "the marks sit in the padding left of the first column")
        #expect(fixture.view.clipsToBounds, "the grid draws only inside its bounds")
    }

    @Test func failureMarksSurviveAReflowingResize() throws {
        let fixture = try Self.fixture(count: 4) { "cmd\($0)-" + String(repeating: "x", count: 30) }
        defer { Self.finish(fixture) }
        let before = TerminalCommandBlocks.failedPrompts(in: fixture.session.shellPromptRecords())
        #expect(before.map(\.exitStatus) == [1, 1])
        fixture.session.engine.resize(columns: 20, rows: 6)
        fixture.view.renderNextFrame()
        let narrow = TerminalCommandBlocks.failedPrompts(in: fixture.session.shellPromptRecords())
        #expect(narrow.map(\.exitStatus) == [1, 1])
        #expect(narrow.map(\.line) != before.map(\.line), "the long prompt lines now take two rows each")
        #expect(fixture.session.lastCommandOutput() == "out3")
    }

    @Test func clearKeepsThePromptLineAndDropsTheMarksAbove() throws {
        let fixture = try Self.fixture()
        defer { Self.finish(fixture) }
        fixture.view.scrollViewport(by: 4)
        fixture.session.clearScrollback()
        fixture.view.renderNextFrame()
        #expect(fixture.session.engine.scrollbackCount == 0)
        #expect(fixture.view.viewport.isAtBottom)
        let screen = fixture.session.engine.snapshot()
        #expect(screen.cursor == TerminalCursorPosition(row: 0, column: 2))
        #expect(screen.characters(atRow: 0, column: 0) == ["%"])
        #expect(fixture.session.shellPromptRecords().count == 1)
        #expect(fixture.session.lastCommandOutput() == nil)
        #expect(fixture.view.failureMarkView.marks.isEmpty)
        #expect(!fixture.session.jumpToPrompt(.previous))
    }
}

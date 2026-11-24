import AppKit
import CoreKit
import Foundation
import SwiftTerm
import TerminalCore
@testable import TerminalKit
import Testing

/// Command blocks on the SwiftTerm engine through the session (brief 49 Peer 4, FR-TERM-22/23/24/27), fed Peer 1's
/// synthetic streams: the same rules as `KiteCommandBlockTests`, with SwiftTerm's own scrolling, selection and buffer.
/// The view's row count comes from the font, so expectations are derived from the prompt rows and `terminal.rows`.
/// The shell is never started.
@MainActor
struct SwiftTermCommandBlockTests {
    private static let viewSize = NSSize(width: 900, height: 420)

    @MainActor
    private struct Fixture {
        let session: SwiftTermSession
        let directory: URL
        let view: KiteTerminalView

        var terminal: Terminal {
            session.terminalView.getTerminal()
        }

        /// The buffer rows of the prompts (scroll-invariant lines less the trimmed count).
        var promptRows: [Int] {
            let base = terminal.buffer.totalLinesTrimmed
            return session.shellPromptRecords().map { $0.promptLine - base }
        }
    }

    /// `count` commands (`cmd0`… printing `out0`…, odd ones exit 1, every third 130 instead), then an idle prompt.
    private static func fixture(count: Int = 40) throws -> Fixture {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        let session = try TerminalTestSupport.makeSession(ShellIntegrationStream.configuration(in: directory))
        session.terminalView.setFrameSize(viewSize)
        let nonce = try #require(session.environment
            .first { $0.hasPrefix("KITE_SHELL_INTEGRATION_NONCE=") }?
            .dropFirst("KITE_SHELL_INTEGRATION_NONCE=".count))
        var stream = ""
        for index in 0 ..< count {
            let exit = index % 3 == 2 ? 130 : index % 2
            stream += ShellIntegrationStream.promptStart + ShellIntegrationStream.command(
                "cmd\(index)", nonce: String(nonce), output: ["out\(index)"], exit: exit
            )
        }
        session.terminalView.feed(byteArray: ShellIntegrationStream.bytes(stream + ShellIntegrationStream.promptStart
                + "% ")[...])
        session.handlePendingShellMarks()
        let fixture = try Fixture(session: session, directory: directory, view: #require(session.kiteView))
        fixture.view.updateFailureMarks()
        return fixture
    }

    private static func cleanUp(_ fixture: Fixture) {
        try? FileManager.default.removeItem(at: fixture.directory) // test cleanup; failure is harmless
    }

    @Test func previousPromptWalksUpToTheFirstPrompt() throws {
        let fixture = try Self.fixture()
        defer { Self.cleanUp(fixture) }
        #expect(fixture.session.hasPromptMarks)
        let top = fixture.terminal.getTopVisibleRow()
        #expect(top > 0, "the output needs the scrollback")
        var tops: [Int] = []
        while fixture.session.jumpToPrompt(.previous) {
            tops.append(fixture.terminal.getTopVisibleRow())
        }
        #expect(tops == fixture.promptRows.filter { $0 < top }.reversed())
        #expect(fixture.terminal.getTopVisibleRow() == 0)
    }

    @Test func nextPromptWalksDownAndStopsAtTheLiveBottom() throws {
        let fixture = try Self.fixture()
        defer { Self.cleanUp(fixture) }
        let bottom = fixture.terminal.getTopVisibleRow()
        fixture.view.scrollTo(row: 0)
        var tops: [Int] = []
        while fixture.session.jumpToPrompt(.next) {
            tops.append(fixture.terminal.getTopVisibleRow())
        }
        let below = fixture.promptRows.filter { $0 > 0 && $0 < bottom }
        #expect(tops == below + [bottom])
    }

    @Test func lastOutputAndItsSelection() throws {
        let fixture = try Self.fixture()
        defer { Self.cleanUp(fixture) }
        #expect(fixture.session.lastCommandOutput() == "out39")
        fixture.view.scrollTo(row: 0)
        #expect(fixture.session.selectLastCommandOutput())
        let outputRow = try #require(fixture.promptRows.dropLast().last) + 1
        #expect(fixture.view.selection.active)
        #expect(fixture.view.selection.start == Position(col: 0, row: outputRow))
        #expect(fixture.view.selection.end == Position(col: 5, row: outputRow))
        #expect(fixture.view.getSelection() == "out39")
        #expect(fixture.terminal.getTopVisibleRow() > 0, "the output was out of view: it was scrolled in")
    }

    @Test func failureMarksShowTheFailedPromptsInView() throws {
        let fixture = try Self.fixture()
        defer { Self.cleanUp(fixture) }
        let records = fixture.session.shellPromptRecords()
        let base = fixture.terminal.buffer.totalLinesTrimmed
        let top = fixture.terminal.getTopVisibleRow()
        let expected = records.compactMap { record -> TerminalFailureMarkView.Mark? in
            let row = record.promptLine - base - top
            guard let status = record.exitStatus, status != 0, (0 ..< fixture.terminal.rows).contains(row) else {
                return nil
            }
            return TerminalFailureMarkView.Mark(row: row, exitStatus: status)
        }
        #expect(!expected.isEmpty)
        #expect(Set(expected.map(\.exitStatus)) == [1, 130])
        #expect(fixture.view.failureMarkView.marks == expected)
        fixture.view.scrollTo(row: 0) // cmd0 exit 0 (row 0), cmd1 exit 1 (row 2), cmd2 exit 130 (row 4)
        #expect(fixture.view.failureMarkView.marks.prefix(2) == [
            TerminalFailureMarkView.Mark(row: 2, exitStatus: 1), TerminalFailureMarkView.Mark(row: 4, exitStatus: 130),
        ])
    }

    /// The marks sit beside the SwiftTerm view in its superview, and SwiftTerm keeps clipping its own drawing (step 49
    /// Lead check: with `clipsToBounds` off, a window showed its scrolled-off rows over the terminal tab strip).
    @Test func failureMarksAreHostedBesideAClippedTerminalView() throws {
        let fixture = try Self.fixture()
        defer { Self.cleanUp(fixture) }
        let host = NSView(frame: CGRect(origin: .zero, size: Self.viewSize))
        host.addSubview(fixture.view)
        fixture.view.updateFailureMarks()
        let marks = fixture.view.failureMarkView
        #expect(fixture.view.clipsToBounds, "SwiftTerm draws only inside its bounds")
        #expect(!marks.marks.isEmpty)
        #expect(marks.superview === host)
        #expect(marks.frame.maxX == fixture.view.frame.minX, "the marks sit in the padding left of the first column")
        #expect(marks.frame.height == fixture.view.frame.height)
        fixture.view.removeFromSuperview()
        #expect(marks.superview == nil, "the marks leave with the view")
        let other = NSView(frame: host.frame)
        other.addSubview(fixture.view)
        #expect(marks.superview === other, "the marks follow the view")
        #expect(fixture.view.clipsToBounds)
    }

    @Test func failureMarksSurviveAReflowingResize() throws {
        let fixture = try Self.fixture(count: 6)
        defer { Self.cleanUp(fixture) }
        let before = TerminalCommandBlocks.failedPrompts(in: fixture.session.shellPromptRecords())
        fixture.terminal.resize(cols: 4, rows: fixture.terminal.rows) // "% cmdN" now wraps
        let narrow = TerminalCommandBlocks.failedPrompts(in: fixture.session.shellPromptRecords())
        #expect(narrow.map(\.exitStatus) == before.map(\.exitStatus))
        #expect(fixture.session.lastCommandOutput() == "out5")
    }

    @Test func clearKeepsThePromptLineAndDropsTheMarksAbove() throws {
        let fixture = try Self.fixture()
        defer { Self.cleanUp(fixture) }
        fixture.session.clearScrollback()
        let terminal = fixture.terminal
        #expect(terminal.buffer.yDisp == 0 && terminal.getTopVisibleRow() == 0)
        #expect(SwiftTermPromptLog.lineCount(of: terminal) == terminal.rows, "no scrollback left")
        #expect(terminal.getCursorLocation().y == 0 && terminal.getCursorLocation().x == 2)
        let firstRow = try #require(terminal.bufferLine(atRow: 0))
        #expect(SwiftTermOutputText.text(of: firstRow, in: terminal, trimRight: true) == "%")
        #expect(fixture.session.shellPromptRecords().count == 1)
        #expect(fixture.session.lastCommandOutput() == nil)
        #expect(fixture.view.failureMarkView.marks.isEmpty)
        #expect(!fixture.session.jumpToPrompt(.previous))
    }

    @Test func noneOfItWritesToTheShell() throws {
        let fixture = try Self.fixture()
        defer { Self.cleanUp(fixture) }
        let spy = SpyTerminalDelegate()
        fixture.session.delegateProxy.target = spy
        _ = fixture.session.jumpToPrompt(.previous)
        _ = fixture.session.jumpToPrompt(.next)
        _ = fixture.session.lastCommandOutput()
        _ = fixture.session.selectLastCommandOutput()
        fixture.session.clearScrollback()
        #expect(spy.sentBytes.isEmpty)
        fixture.session.delegateProxy.target = fixture.view
    }
}

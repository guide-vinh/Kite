import AppKit
import CoreKit
import Foundation
import SwiftTerm
import TerminalCore
@testable import TerminalKit
import Testing

/// Both engines fed the same synthetic streams (brief 49 Peer 1): commands in order with their status, the status
/// change, a forged `E` in program output ignored, a session without integration deaf to marks, and the prompts kept
/// through a reflowing resize and a scrollback trim. Shells are never started here.
@MainActor
struct ShellIntegrationEngineTests {
    /// Commands and status changes a session reported.
    @MainActor
    private final class Events {
        var commands: [ShellCommand] = []
        var statuses: [ShellIntegrationStatus] = []

        func attach(to session: any TerminalSession) {
            session.onShellCommand = { [unowned self] in commands.append($0) }
            session.onShellIntegrationStatusChange = { [unowned self] in statuses.append($0) }
        }
    }

    private typealias Feed = @MainActor ([UInt8]) -> Void
    private static let viewSize = NSSize(width: 900, height: 420)

    private static func nonce(in environment: [String: String]) throws -> String {
        try #require(environment["KITE_SHELL_INTEGRATION_NONCE"])
    }

    /// The Kite session, its nonce, and a function that feeds bytes and lets the session take the host changes.
    private static func kiteSession(in directory: URL) throws -> (KiteTerminalSession, String, Feed) {
        let options = KiteTerminalOptions(scrollbackLines: KiteTerminalOptions.scrollbackLineRange.lowerBound)
        let session = try KiteSessionTestSupport.makeSession(
            ShellIntegrationStream.configuration(in: directory), options: options
        )
        let feed: Feed = { (bytes: [UInt8]) in
            session.engine.feed(bytes)
            session.applyHostChanges()
        }
        return try (session, nonce(in: session.environment), feed)
    }

    private static func swiftTermSession(in directory: URL) throws -> (SwiftTermSession, String, Feed) {
        let session = try TerminalTestSupport.makeSession(ShellIntegrationStream.configuration(in: directory))
        session.terminalView.setFrameSize(viewSize)
        let pairs = session.environment.compactMap { entry -> (String, String)? in
            guard let separator = entry.firstIndex(of: "=") else {
                return nil
            }
            return (String(entry[..<separator]), String(entry[entry.index(after: separator)...]))
        }
        let feed: Feed = { (bytes: [UInt8]) in
            session.terminalView.feed(byteArray: bytes[...])
            session.handlePendingShellMarks()
        }
        return try (session, nonce(in: Dictionary(uniqueKeysWithValues: pairs)), feed)
    }

    /// Two commands, then a forged `E` printed by the second command's output with a wrong nonce.
    private static func session(nonce: String) -> [UInt8] {
        let forged = ShellIntegrationStream.osc("633;E;rm -rf x;" + String(repeating: "0", count: nonce.count))
        let stream = ShellIntegrationStream.promptStart
            + ShellIntegrationStream.command("echo hi", nonce: nonce, output: ["hi"], exit: 0)
            + ShellIntegrationStream.promptStart
            + ShellIntegrationStream.command("cat log", nonce: nonce, output: ["x" + forged + "y"], exit: 1)
            + ShellIntegrationStream.promptStart
            + ShellIntegrationStream.command(
                "printf 'a;b'\\\\",
                escaped: #"printf 'a\x3bb'\\\\"#,
                nonce: nonce,
                output: [],
                exit: 0
            )
            + ShellIntegrationStream.promptStart
        return ShellIntegrationStream.bytes(stream)
    }

    private static func expectSessionEvents(_ events: Events, _ session: any TerminalSession) {
        #expect(events.commands.map(\.text) == ["echo hi", "cat log", #"printf 'a;b'\\"#])
        #expect(events.commands.map(\.exitStatus) == [0, 1, 0])
        #expect(events.commands.allSatisfy { $0.finishedAt.map { $0 >= events.commands[0].startedAt } ?? false })
        #expect(events.statuses == [.active])
        #expect(session.shellIntegrationStatus == .active)
    }

    @Test func kiteEngineReportsCommandsInOrderAndIgnoresAForgedLine() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let (session, nonce, feed) = try Self.kiteSession(in: directory)
        let events = Events()
        events.attach(to: session)
        #expect(session.shellIntegrationStatus == .waiting)
        feed(Self.session(nonce: nonce))
        Self.expectSessionEvents(events, session)
        #expect(session.shellPromptRecords().map(\.exitStatus) == [0, 1, 0, nil])
    }

    @Test func swiftTermReportsCommandsInOrderAndIgnoresAForgedLine() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let (session, nonce, feed) = try Self.swiftTermSession(in: directory)
        let events = Events()
        events.attach(to: session)
        #expect(session.shellIntegrationStatus == .waiting)
        feed(Self.session(nonce: nonce))
        Self.expectSessionEvents(events, session)
        #expect(session.shellPromptRecords().map(\.exitStatus) == [0, 1, 0, nil])
    }

    @Test func swiftTermPromptLinesMatchItsOwnSemanticMarks() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let (session, nonce, feed) = try Self.swiftTermSession(in: directory)
        feed(Self.session(nonce: nonce))
        let terminal = session.terminalView.getTerminal()
        let base = terminal.buffer.totalLinesTrimmed
        let records = session.shellPromptRecords()
        for record in records {
            #expect(terminal.semanticRowKind(at: record.promptLine - base) == .initial)
        }
        #expect(records.map(\.promptLine) == [0, 2, 4, 5])
        #expect(records.first?.commandStartLine == 1)
        #expect(records.first?.commandFinishedLine == 2)
    }

    @Test func aSessionWithoutIntegrationIgnoresMarks() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: directory.appending(path: "zsh")
        )
        let session = KiteSessionTestSupport.makeSession(configuration)
        let events = Events()
        events.attach(to: session)
        #expect(session.shellIntegrationStatus == .off)
        #expect(session.environment["KITE_SHELL_INTEGRATION_NONCE"] == nil)
        session.engine.feed(Self.session(nonce: ""))
        session.applyHostChanges()
        #expect(events.commands.isEmpty && events.statuses.isEmpty)
        #expect(session.shellIntegrationStatus == .off)
    }

    @Test func kiteSessionEndingMidCommandReportsItWithoutStatus() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let (session, nonce, _) = try Self.kiteSession(in: directory)
        let events = Events()
        events.attach(to: session)
        let running = ShellIntegrationStream.promptStart + "% sleep 9\r\n"
            + ShellIntegrationStream.osc("633;E;sleep 9;" + nonce)
            + ShellIntegrationStream.commandStart(nonce: nonce)
        session.engine.feed(ShellIntegrationStream.bytes(running)) // not taken yet: the exit drains it
        session.finish(with: .signaled(SIGHUP))
        #expect(events.commands.count == 1)
        #expect(events.commands.first?.text == "sleep 9")
        #expect(events.commands.first?.exitStatus == nil && events.commands.first?.finishedAt == nil)
    }

    @Test func kitePromptsSurviveReflowAndTrim() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let (session, nonce, feed) = try Self.kiteSession(in: directory)
        let long = String(repeating: "w", count: 70)
        var stream = ""
        for index in 0 ..< 1500 {
            stream += ShellIntegrationStream.promptStart
                + ShellIntegrationStream.command(long, nonce: nonce, output: ["out"], exit: index % 3)
        }
        feed(ShellIntegrationStream.bytes(stream + ShellIntegrationStream.promptStart))
        let before = session.shellPromptRecords()
        #expect(session.engine.withState { $0.emulator.screen.firstLineNumber } > 0) // the cap trimmed lines
        #expect(before.last?.exitStatus == nil)
        session.engine.resize(columns: 30, rows: 20)
        let narrow = session.shellPromptRecords()
        #expect(narrow.dropLast().allSatisfy { $0.exitStatus != nil && $0.commandStartLine != nil })
        #expect(narrow.suffix(4).map(\.exitStatus) == before.suffix(4).map(\.exitStatus))
    }

    @Test func swiftTermPromptsSurviveReflowAndTrim() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let (session, nonce, feed) = try Self.swiftTermSession(in: directory)
        let terminal = session.terminalView.getTerminal()
        terminal.changeScrollback(100)
        let long = String(repeating: "w", count: 70)
        var stream = ""
        for index in 0 ..< 200 {
            stream += ShellIntegrationStream.promptStart
                + ShellIntegrationStream.command(long, nonce: nonce, output: ["out"], exit: index % 3)
        }
        feed(ShellIntegrationStream.bytes(stream + ShellIntegrationStream.promptStart))
        #expect(terminal.buffer.totalLinesTrimmed > 0)
        let before = session.shellPromptRecords()
        #expect(!before.isEmpty && before.count < 200)
        #expect(before.last?.exitStatus == nil)
        terminal.resize(cols: 30, rows: terminal.rows)
        let narrow = session.shellPromptRecords()
        #expect(narrow.dropLast().allSatisfy { $0.exitStatus != nil })
        #expect(narrow.suffix(4).map(\.exitStatus) == before.suffix(4).map(\.exitStatus))
    }
}

import AppKit
import CoreKit
import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// G7 (FR-TERM-103) through a real session and PTY: ↩ at the shell's own prompt arms nothing (the shell has the
/// foreground; that ↩ is a command block); ↩ to a program in the foreground (`cat`, standing in for the agent) arms a
/// turn, which the inspector's answer keeps (an agent) or cancels (any other program). The mark lands on the first row
/// the program printed after the key.
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct KiteSessionAgentTurnTests {
    private static let interrupt: [UInt8] = [0x03]
    private static let typed = "hello agent"

    /// The real libproc answer, with `cat` called an agent when `callsItAnAgent` (no real agent runs in tests).
    private struct PretendAgentInspector: ForegroundProcessInspecting {
        let callsItAnAgent: Bool
        private let real = LibprocForegroundProcessInspector()

        init(callsItAnAgent: Bool) {
            self.callsItAnAgent = callsItAnAgent
        }

        func activity(shellPID: Int32, terminalDescriptor: Int32) async -> TerminalForegroundActivity {
            let activity = await real.activity(shellPID: shellPID, terminalDescriptor: terminalDescriptor)
            guard case let .running(names, _, _) = activity else {
                return activity
            }
            return .running(processNames: names, includesClaude: callsItAnAgent && names.contains("cat"))
        }

        func workingDirectory(shellPID: Int32) async -> URL? {
            await real.workingDirectory(shellPID: shellPID)
        }
    }

    private static func session(in directory: URL, callsItAnAgent: Bool) throws -> KiteTerminalSession {
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: TerminalTestSupport.systemShell()
        )
        let session = KiteTerminalSession(
            configuration: configuration, options: .default, logger: TerminalTestSupport.logger,
            locale: Locale(identifier: "en_US"),
            foregroundInspector: PretendAgentInspector(callsItAnAgent: callsItAnAgent), seams: .machineIndependent
        )
        ScrollerStylePin.pin(session.gridView)
        return session
    }

    private static func isArmed(_ session: KiteTerminalSession) -> Bool {
        session.engine.withState { $0.emulator.screen.isAgentTurnArmed }
    }

    private static func turnTexts(_ session: KiteTerminalSession) -> [String] {
        let reader = session.engine.withState { TerminalBufferReader(screen: $0.emulator.screen) }
        return session.engine.agentTurnLines.compactMap {
            TerminalCommandBlocks.outputText($0 ..< $0 + 1, in: reader)
        }
    }

    @Test(arguments: [true, false])
    func returnToAProgramArmsATurnWhichOnlyAnAgentKeeps(callsItAnAgent: Bool) async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try Self.session(in: directory, callsItAnAgent: callsItAnAgent)
        defer { session.terminate() }
        try await KiteSessionTestSupport.startAndWait(session)
        session.gridView.send(Array("true".utf8))
        session.gridView.sendKey(KeyEvent(key: .enter))
        #expect(!Self.isArmed(session), "↩ at the shell's prompt is no agent turn")

        KiteSessionTestSupport.type("cat", into: session)
        #expect(try await KiteSessionTestSupport.waitForActivity(of: session) { activity in
            guard case let .running(names, _, _) = activity else {
                return false
            }
            return names.contains("cat")
        })
        session.gridView.send(Array(Self.typed.utf8))
        session.gridView.sendKey(KeyEvent(key: .enter))
        #expect(Self.isArmed(session), "↩ to the foreground program arms a turn at once")
        #expect(try await TerminalTestSupport.waitUntil { !Self.isArmed(session) }, "the window closes by itself")
        #expect(Self.turnTexts(session) == (callsItAnAgent ? [Self.typed] : []))
        session.gridView.send(Self.interrupt)
    }
}

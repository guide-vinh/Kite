import Foundation
@testable import TerminalKit
import Testing

/// Real bytes through each engine to the bell state (Q10): a `0x07` rings once; the `0x07` that ends an OSC string is
/// the terminator and never rings.
@MainActor
struct TerminalBellEngineTests {
    private static let bell: UInt8 = 0x07
    private static let escape: UInt8 = 0x1B
    private static let osc: [UInt8] = [escape, UInt8(ascii: "]")] + Array("2;a title".utf8) + [bell]
    private static let deviceAttributesQuery: [UInt8] = [escape, UInt8(ascii: "["), UInt8(ascii: "c")]

    /// Records bells into a `TerminalBellState` (the App's path): in view, motion on, every bell far from the last.
    private final class BellRecorder {
        var state = TerminalBellState()
        var time = ContinuousClock.now

        func ring() {
            state.ring(visibility: .inView, reduceMotion: false, now: time)
            time += .seconds(5)
        }
    }

    // MARK: Kite terminal

    private func kiteSession() throws -> KiteTerminalSession {
        try KiteSessionTestSupport.makeSession(TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory, shell: TerminalTestSupport.systemShell()
        ))
    }

    private func deliver(_ bytes: [UInt8], to session: KiteTerminalSession) {
        bytes.withUnsafeBytes { session.pump.deliver($0) }
        session.applyHostChanges()
    }

    @Test func kiteBellReachesTheStateAndSeveralInOneWakeRingOnce() throws {
        let session = try kiteSession()
        let recorder = BellRecorder()
        var calls = 0
        session.onBell = {
            calls += 1
            recorder.ring()
        }

        deliver([Self.bell, Self.bell, Self.bell], to: session)
        #expect(calls == 1)
        #expect(recorder.state.flashGeneration == 1)

        deliver(Self.osc, to: session)
        #expect(calls == 1)
        #expect(session.title == "a title")
        session.applyHostChanges()
        #expect(calls == 1)
    }

    @Test func kiteTypedInputIsReported() throws {
        let session = try kiteSession()
        var inputs = 0
        session.onUserInput = { inputs += 1 }
        session.gridView.onInput?(Array("a".utf8))
        #expect(inputs == 1)
    }
}

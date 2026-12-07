@testable import TerminalKit
import Testing

/// UX1-10: New AI Session holds its startup command while the tool check runs. Nothing is typed during the hold; a
/// release that types delivers a command that came due meanwhile at once (else at its usual time); a release that
/// does not type forgets it.
@MainActor
struct TerminalStartupCommandGateHoldTests {
    private static let quiet: Duration = .milliseconds(100)
    private static let cap: Duration = .seconds(2)
    private static let command = "kite-tool --flag"
    private static let expected = Array(command.utf8) + [0x0D]

    private final class Sent {
        var deliveries: [[UInt8]] = []
    }

    private func makeGate(command: String? = command)
        -> (TerminalStartupCommandGate, ManualStartupCommandScheduler, Sent)
    {
        let clock = ManualStartupCommandScheduler()
        let sent = Sent()
        let gate = TerminalStartupCommandGate(
            command: command, quietInterval: Self.quiet, maximumWait: Self.cap, schedule: clock.scheduler
        )
        gate.onDeliver = { sent.deliveries.append($0) }
        return (gate, clock, sent)
    }

    @Test func nothingIsTypedWhileHeldAndTheDueCommandIsTypedAtTheRelease() {
        let (gate, clock, sent) = makeGate()
        gate.hold()
        gate.shellStarted()
        gate.outputReceived()
        clock.advance(by: Self.quiet)
        #expect(sent.deliveries.isEmpty, "the first prompt came, but the check still runs")
        #expect(gate.isPending)
        gate.release(typing: true)
        #expect(sent.deliveries == [Self.expected])
        clock.advance(by: Self.cap)
        #expect(sent.deliveries.count == 1, "once")
    }

    @Test func aReplacedCommandIsTypedInsteadAndOnlyWhileOneWaits() {
        let (gate, clock, sent) = makeGate()
        gate.hold()
        gate.shellStarted()
        gate.outputReceived()
        clock.advance(by: Self.quiet)
        gate.replace(command: "other --option")
        gate.release(typing: true)
        #expect(sent.deliveries == [Array("other --option\r".utf8)])
        gate.replace(command: "late")
        #expect(!gate.isPending)
        let (dropped, _, none) = makeGate()
        dropped.cancel()
        dropped.replace(command: "late")
        dropped.shellStarted()
        dropped.release(typing: true)
        #expect(!dropped.isPending && none.deliveries.isEmpty)
    }

    @Test func aReleaseBeforeThePromptTypesAtTheUsualTime() {
        let (gate, clock, sent) = makeGate()
        gate.hold()
        gate.shellStarted()
        gate.release(typing: true)
        #expect(sent.deliveries.isEmpty)
        gate.outputReceived()
        clock.advance(by: Self.quiet)
        #expect(sent.deliveries == [Self.expected])
    }

    @Test func theCapDuringTheHoldWaitsForTheRelease() {
        let (gate, clock, sent) = makeGate()
        gate.hold()
        gate.shellStarted()
        clock.advance(by: Self.cap)
        #expect(sent.deliveries.isEmpty)
        gate.release(typing: true)
        #expect(sent.deliveries == [Self.expected])
    }

    @Test(arguments: [true, false])
    func aReleaseWithoutTypingForgetsTheCommand(afterPrompt: Bool) {
        let (gate, clock, sent) = makeGate()
        gate.hold()
        gate.shellStarted()
        gate.outputReceived()
        if afterPrompt {
            clock.advance(by: Self.quiet)
        }
        gate.release(typing: false)
        #expect(!gate.isPending)
        clock.advance(by: Self.cap)
        #expect(sent.deliveries.isEmpty)
    }

    /// The user typed first: the command is gone, and the release does not bring it back.
    @Test func aCancelDuringTheHoldWins() {
        let (gate, clock, sent) = makeGate()
        gate.hold()
        gate.shellStarted()
        gate.outputReceived()
        clock.advance(by: Self.quiet)
        gate.cancel()
        gate.release(typing: true)
        clock.advance(by: Self.cap)
        #expect(sent.deliveries.isEmpty)
    }

    @Test func holdingWithoutACommandDoesNothing() {
        let (gate, clock, sent) = makeGate(command: nil)
        gate.hold()
        gate.shellStarted()
        gate.outputReceived()
        clock.advance(by: Self.cap)
        gate.release(typing: true)
        #expect(sent.deliveries.isEmpty)
        #expect(!gate.isPending)
    }
}

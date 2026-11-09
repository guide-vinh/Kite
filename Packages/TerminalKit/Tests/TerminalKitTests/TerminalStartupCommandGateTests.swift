@testable import TerminalKit
import Testing

@MainActor
struct TerminalStartupCommandGateTests {
    private static let quiet: Duration = .milliseconds(100)
    private static let cap: Duration = .seconds(2)
    private static let command = "kite-tool --flag"
    private static let expected = Array(command.utf8) + [0x0D]

    private final class Sent {
        var deliveries: [[UInt8]] = []
    }

    private func makeGate(
        command: String? = command
    ) -> (TerminalStartupCommandGate, ManualStartupCommandScheduler, Sent) {
        let clock = ManualStartupCommandScheduler()
        let sent = Sent()
        let gate = TerminalStartupCommandGate(
            command: command, quietInterval: Self.quiet, maximumWait: Self.cap, schedule: clock.scheduler
        )
        gate.onDeliver = { sent.deliveries.append($0) }
        return (gate, clock, sent)
    }

    @Test func nothingIsDeliveredBeforeTheFirstOutput() {
        let (gate, clock, sent) = makeGate()
        gate.shellStarted()
        clock.advance(by: Self.cap - .milliseconds(1))
        #expect(sent.deliveries.isEmpty)
        #expect(gate.isPending)
    }

    @Test func deliveredAfterOutputThenQuiet() {
        let (gate, clock, sent) = makeGate()
        gate.shellStarted()
        gate.outputReceived()
        clock.advance(by: Self.quiet - .milliseconds(1))
        #expect(sent.deliveries.isEmpty)
        clock.advance(by: .milliseconds(1))
        #expect(sent.deliveries == [Self.expected])
        #expect(!gate.isPending)
    }

    @Test func eachOutputRestartsTheQuietWait() {
        let (gate, clock, sent) = makeGate()
        gate.shellStarted()
        gate.outputReceived()
        for _ in 0 ..< 5 {
            clock.advance(by: Self.quiet - .milliseconds(1))
            gate.outputReceived()
        }
        #expect(sent.deliveries.isEmpty)
        clock.advance(by: Self.quiet)
        #expect(sent.deliveries == [Self.expected])
    }

    @Test func aShellThatPrintsNothingGetsTheCommandAtTheCap() {
        let (gate, clock, sent) = makeGate()
        gate.shellStarted()
        clock.advance(by: Self.cap)
        #expect(sent.deliveries == [Self.expected])
    }

    @Test func aShellThatNeverStopsPrintingGetsTheCommandAtTheCap() {
        let (gate, clock, sent) = makeGate()
        gate.shellStarted()
        let steps = Int(Self.cap / (Self.quiet / 2))
        for _ in 0 ..< (steps - 1) {
            gate.outputReceived()
            clock.advance(by: Self.quiet / 2)
        }
        #expect(sent.deliveries.isEmpty)
        clock.advance(by: Self.quiet / 2)
        #expect(sent.deliveries == [Self.expected])
    }

    @Test func deliveredExactlyOnce() {
        let (gate, clock, sent) = makeGate()
        gate.shellStarted()
        gate.outputReceived()
        clock.advance(by: Self.quiet)
        gate.outputReceived()
        clock.advance(by: Self.cap * 2)
        #expect(sent.deliveries == [Self.expected])
    }

    @Test func outputBeforeTheShellStartedCounts() {
        let (gate, clock, sent) = makeGate()
        gate.outputReceived()
        clock.advance(by: Self.cap)
        #expect(sent.deliveries.isEmpty, "bytes cannot be written before the shell started")
        gate.shellStarted()
        clock.advance(by: Self.quiet)
        #expect(sent.deliveries == [Self.expected])
    }

    @Test func cancelBeforeTheStartPreventsDelivery() {
        let (gate, clock, sent) = makeGate()
        gate.cancel()
        gate.shellStarted()
        gate.outputReceived()
        clock.advance(by: Self.cap * 2)
        #expect(sent.deliveries.isEmpty)
    }

    @Test func cancelAfterOutputPreventsDelivery() {
        let (gate, clock, sent) = makeGate()
        gate.shellStarted()
        gate.outputReceived()
        clock.advance(by: Self.quiet / 2)
        gate.cancel()
        clock.advance(by: Self.cap * 2)
        #expect(sent.deliveries.isEmpty)
        #expect(!gate.isPending)
    }

    /// The user's first key (`cancel()`, wired in both engines): nothing is delivered later, whichever timer fires.
    @Test func cancelAfterTheStartBeforeOutputPreventsDeliveryAtTheCapAndOnLaterOutput() {
        let (gate, clock, sent) = makeGate()
        gate.shellStarted()
        gate.cancel()
        gate.outputReceived()
        clock.advance(by: Self.cap + Self.quiet)
        #expect(sent.deliveries.isEmpty)
        #expect(!gate.isPending)
    }

    @Test func aSecondStartDoesNotAddAnotherCap() {
        let (gate, clock, _) = makeGate()
        gate.shellStarted()
        gate.shellStarted()
        #expect(clock.requestedDelays == [Self.cap])
    }

    @Test func noCommandMeansNothingIsEverScheduledOrDelivered() {
        let (gate, clock, sent) = makeGate(command: nil)
        gate.shellStarted()
        gate.outputReceived()
        clock.advance(by: Self.cap * 2)
        #expect(!gate.isPending)
        #expect(clock.requestedDelays.isEmpty)
        #expect(sent.deliveries.isEmpty)
    }

    @Test func aReleasedGateDoesNothingWhenItsTimersFire() {
        let clock = ManualStartupCommandScheduler()
        var gate: TerminalStartupCommandGate? = TerminalStartupCommandGate(
            command: Self.command, quietInterval: Self.quiet, maximumWait: Self.cap, schedule: clock.scheduler
        )
        gate?.shellStarted()
        gate?.outputReceived()
        gate = nil
        clock.advance(by: Self.cap * 2)
    }
}

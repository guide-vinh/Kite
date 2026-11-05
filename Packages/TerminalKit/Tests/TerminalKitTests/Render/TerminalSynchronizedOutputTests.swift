import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Synchronized output (mode 2026, TE-REN-06; T10 test 12): frames are held while the program draws, published when
/// it resets the mode, and never held longer than `TerminalKitTiming.synchronizedOutputTimeout`.
@MainActor
struct TerminalSynchronizedOutputTests {
    private static let size = CGSize(width: 300, height: 120)
    private static let timeout = TerminalKitTiming.synchronizedOutputTimeout
    private static let beginSync = "\u{1B}[?2026h"
    private static let endSync = "\u{1B}[?2026l"

    /// A clock the test moves by hand.
    private final class ManualClock {
        var now = ContinuousClock.now
    }

    private static func idleView(clock: ManualClock) throws -> (TerminalEngine, TerminalGridView) {
        let engine = TerminalEngine(columns: 10, rows: 3)
        let view = try RenderTestSupport.view(engine: engine, size: size)
        view.currentTime = { clock.now }
        view.renderNextFrame()
        view.renderNextFrame()
        return (engine, view)
    }

    /// The text of row `index` as the view holds it, without trailing blanks.
    private static func text(ofRow index: Int = 0, in view: TerminalGridView) -> String {
        guard view.rows.indices.contains(index) else {
            return ""
        }
        let row = view.rows[index].row
        return row.cells.map { row.text(of: $0) }.joined().trimmingCharacters(in: .whitespaces)
    }

    @Test func timeoutIsAtMost150Milliseconds() {
        #expect(Self.timeout > .zero)
        #expect(Self.timeout <= .milliseconds(150))
    }

    @Test func framesAreHeldUntilTheProgramResetsTheMode() throws {
        let clock = ManualClock()
        let (engine, view) = try Self.idleView(clock: clock)
        engine.feed(Array("\(Self.beginSync)held".utf8))
        view.outputDidArrive() // the wake: the display link runs
        view.renderNextFrame()
        #expect(Self.text(in: view).isEmpty)
        #expect(!view.isDisplayLinkPaused) // a held step keeps the link ticking, so the frame is published later

        clock.now += Self.timeout / 2
        view.renderNextFrame()
        #expect(Self.text(in: view).isEmpty)

        engine.feed(Array(Self.endSync.utf8))
        view.renderNextFrame()
        #expect(Self.text(in: view) == "held")
    }

    @Test func aHeldFrameIsPublishedAfterTheTimeout() throws {
        let clock = ManualClock()
        let (engine, view) = try Self.idleView(clock: clock)
        engine.feed(Array("\(Self.beginSync)stuck".utf8))
        view.renderNextFrame()
        clock.now += Self.timeout - .milliseconds(1)
        view.renderNextFrame()
        #expect(Self.text(in: view).isEmpty)

        clock.now += .milliseconds(1)
        view.renderNextFrame()
        #expect(Self.text(in: view) == "stuck")
        #expect(engine.modes.synchronizedOutput) // published although the program never reset the mode

        // The mode is still set: the next output starts a new hold.
        engine.feed(Array("\r\nnext".utf8))
        view.renderNextFrame()
        #expect(Self.text(ofRow: 1, in: view).isEmpty)
        clock.now += Self.timeout
        view.renderNextFrame()
        #expect(Self.text(ofRow: 1, in: view) == "next")
    }

    @Test func holdStartsAtTheFirstStepAndEndsWithTheMode() {
        var hold = TerminalSynchronizedOutputHold(timeout: Self.timeout)
        let start = ContinuousClock.now
        let steps: [(isSynchronized: Bool, now: ContinuousClock.Instant)] = [
            (false, start), (true, start), (true, start + Self.timeout / 2), (false, start + Self.timeout / 2),
            (true, start + Self.timeout), (true, start + Self.timeout * 2), (true, start + Self.timeout * 2),
        ]
        var held: [Bool] = []
        for step in steps {
            held.append(hold.holds(isSynchronized: step.isSynchronized, now: step.now))
        }
        // A reset publishes at once; a hold started at `timeout` publishes at `2 × timeout`, then a new one starts.
        #expect(held == [false, true, true, false, true, false, true])
    }
}

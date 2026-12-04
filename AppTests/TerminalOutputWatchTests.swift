import Foundation
@testable import Kite
import Testing

/// CHATSEND: the composer's wait for the program's answer to its paste ends at the next chunk of output (also one the
/// action itself caused at once) or at the limit, and never hangs.
@MainActor
struct TerminalOutputWatchTests {
    private static let neverEnds: @Sendable (Duration) async throws -> Void = { _ in
        try await Task.sleep(for: .seconds(3600))
    }

    @Test func outputDuringTheActionEndsTheWaitAtOnce() async {
        let watch = TerminalOutputWatch()
        let answered = await watch.output(after: { watch.noteOutput() }, within: .seconds(1), sleep: Self.neverEnds)
        #expect(answered)
    }

    @Test func outputAfterTheActionEndsTheWait() async {
        let watch = TerminalOutputWatch()
        var acted = false
        let wait = Task { await watch.output(after: { acted = true }, within: .seconds(1), sleep: Self.neverEnds) }
        #expect(await Poll.until { acted })
        watch.noteOutput()
        #expect(await wait.value)
    }

    @Test func noOutputEndsAtTheLimit() async {
        let watch = TerminalOutputWatch()
        let answered = await watch.output(after: {}, within: .milliseconds(1), sleep: { _ in })
        #expect(!answered)
        watch.noteOutput() // A late chunk resumes nothing twice.
    }

    @Test func outputBeforeTheWaitDoesNotCount() async {
        let watch = TerminalOutputWatch()
        watch.noteOutput()
        let answered = await watch.output(after: {}, within: .milliseconds(1), sleep: { _ in })
        #expect(!answered)
    }
}

import LiveCheckCore

/// One live check implementation. `id` must be a `CheckCatalog` id. `run` returns the outcome; a thrown
/// `InputGateError.focusLost` or `.screenLocked` interrupts it (the run waits, relaunches the copy and runs it again
/// from its start, `CheckResumer`), `.runAborted` aborts the run, any other error fails
/// the check with its message. The runner bounds every run by the catalog entry's `timeout` and takes a screenshot
/// of the copy's window afterwards; take more with `context.screenshot()`.
@MainActor
protocol Check: Sendable {
    var id: String { get }
    func run(_ context: CheckContext) async throws -> CheckOutcome
}

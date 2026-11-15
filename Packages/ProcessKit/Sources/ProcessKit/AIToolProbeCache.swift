import CoreKit

/// The login-shell probe's answers for New AI Session (UX1-10), per tool name and environment: one probe per pair for
/// the app's run, and a trigger during a running probe waits for that one instead of starting another.
///
/// Only a definite answer is kept: `.undetermined` (a timeout, a shell that gave no answer) is asked again next time.
/// The environment is captured once at launch, so a tool installed later is seen after a restart, as with `PATH`.
actor AIToolProbeCache {
    private struct Entry {
        let name: String
        let environment: ShellEnvironment
        let answer: Task<AIToolAvailability, Never>
    }

    /// A handful at most (one environment per app run, one or two tool names): a list compared by value.
    private var entries: [Entry] = []

    /// The answer for `name` in `environment`, from the cache or from `probe` (run once per pair while it answers).
    func availability(
        of name: String,
        in environment: ShellEnvironment,
        probe: @escaping @Sendable () async -> AIToolAvailability
    ) async -> AIToolAvailability {
        if let entry = entries.first(where: { $0.name == name && $0.environment == environment }) {
            return await entry.answer.value
        }
        let answer = Task { await probe() }
        entries.append(Entry(name: name, environment: environment, answer: answer))
        let result = await answer.value
        if result == .undetermined {
            entries.removeAll { $0.name == name && $0.environment == environment }
        }
        return result
    }
}

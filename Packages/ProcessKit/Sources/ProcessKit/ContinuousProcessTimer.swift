/// The production `ProcessTimer`: real time (`Task.sleep` on the continuous clock).
public struct ContinuousProcessTimer: ProcessTimer {
    public init() {}

    public func sleep(for duration: Duration) async throws {
        try await Task.sleep(for: duration)
    }
}

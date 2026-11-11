/// V1 checks (V1.soak, V1.replay, V1.claude, V1.switch8, V1.restore, V1.perf). Empty until a later Peer adds
/// implementations.
@MainActor
enum V1Group {
    static func checks() -> [any Check] {
        []
    }
}

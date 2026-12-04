/// The audit0110 checks (`AU.*`): live cover a QA Peer added for 0.1.10 features without any.
@MainActor
enum AuditGroup {
    static func checks() -> [any Check] {
        [AuditTrustCheck()]
    }
}

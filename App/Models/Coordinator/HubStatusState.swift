import Foundation

/// What a project's `docs/slp/STATUS.md` says of its Supervisor in its `state:` line (HUBV2). Pure
/// (`HubStatusFileTests`).
enum HubStatusState: Sendable, Equatable {
    case blocked
    /// Waiting for the user (`waiting-PO`, "needs PO").
    case waitingForUser
    case running
    /// Idle or done.
    case idle
    /// A state the dashboard does not know, or none.
    case other

    private static let waitingWords = [
        "waiting-po",
        "waiting po",
        "waiting on po",
        "waiting for po",
        "needs po",
        "chờ po",
    ]
    private static let runningWords = ["running", "working", "in progress", "đang chạy", "đang làm"]
    private static let idleWords = ["idle", "done", "xong", "nghỉ"]
    private static let blockedWords = ["blocked", "bị chặn", "vướng"]

    init(_ value: String?) {
        let text = (value ?? "").lowercased()
        if Self.blockedWords.contains(where: text.hasPrefix) {
            self = .blocked
        } else if Self.waitingWords.contains(where: text.contains) {
            self = .waitingForUser
        } else if Self.runningWords.contains(where: text.hasPrefix) {
            self = .running
        } else if Self.idleWords.contains(where: text.hasPrefix) {
            self = .idle
        } else {
            self = .other
        }
    }
}

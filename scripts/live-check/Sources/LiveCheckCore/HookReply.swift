import Foundation

/// The copy's answer to one `CopyHook` command: done or not, and its short reason (never typed text).
public struct HookReply: Sendable, Equatable {
    public let isDone: Bool
    public let detail: String

    public init(isDone: Bool, detail: String) {
        self.isDone = isDone
        self.detail = detail
    }
}

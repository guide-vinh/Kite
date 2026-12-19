#if DEBUG
    import Foundation

    /// The live-check hook's answer to one command (`LiveCheckHook`): done or not, and a short reason (never the text).
    struct LiveCheckHookReply: Equatable {
        enum Key {
            static let id = "id"
            static let done = "done"
            static let detail = "detail"
        }

        let isDone: Bool
        let detail: String

        func userInfo(id: String) -> [AnyHashable: Any] {
            [Key.id: id, Key.done: isDone ? 1 : 0, Key.detail: detail]
        }
    }
#endif

#if DEBUG
    import Foundation

    /// The distributed notification names of the live-check hook (`LiveCheckHook`), scoped to the copy's bundle id.
    struct LiveCheckHookNames: Equatable {
        let command: Notification.Name
        let reply: Notification.Name

        init(bundleID: String) {
            command = Notification.Name("\(bundleID).liveCheck.command")
            reply = Notification.Name("\(bundleID).liveCheck.reply")
        }
    }
#endif

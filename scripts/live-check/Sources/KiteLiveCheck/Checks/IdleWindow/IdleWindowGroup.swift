/// IDLEWIN checks (`IW.*`): real pointer, real keys or a frontmost copy; run by scripts/live-check/idle-window.sh.
@MainActor
enum IdleWindowGroup {
    static func checks() -> [any Check] {
        [
            LiveFreeCycleCheck(id: "IW.cycle", realKeys: true), IdleEditCheck(), IdleContextMenuCheck(),
            IdleTerminalClipboardCheck(), IdleChatDropCheck(), IdleHunkCheck(),
        ]
    }
}

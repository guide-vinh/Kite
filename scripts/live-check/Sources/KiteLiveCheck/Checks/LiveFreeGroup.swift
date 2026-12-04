/// The LIVEFREE checks (`LF.*`): written for `--mode background` (AX actions and the copy's command channel only).
@MainActor
enum LiveFreeGroup {
    static func checks() -> [any Check] {
        [
            LiveFreeTermsCheck(), LiveFreeChatCheck(), LiveFreeRailCheck(), HubDashCheck(), ChatSendCheck(),
            LiveFreeCycleCheck(), LiveFreeCurrentLineCheck(),
        ]
    }
}

/// The step 43 checks (terminal daily polish, 43.1–43.9; Peer 7 of LC1). They drive the copy through `T43Driver`
/// (built on `TerminalDriver` and `V1Workspace`); each one opens its own fixture projects, removes the folders it
/// made and closes its projects at the end.
@MainActor
enum T43Group {
    static func checks() -> [any Check] {
        [
            T43ClaudeJoinCheck(),
            T43InactiveTitlesCheck(),
            T43DisplayTitleCheck(),
            T43RenameCheck(),
            T43RestoreTabsCheck(),
            T43OverflowSidesCheck(),
            T43WatchBannerCheck(),
            T43SidebarGapCheck(),
            T43TooltipsCheck(),
        ]
    }
}

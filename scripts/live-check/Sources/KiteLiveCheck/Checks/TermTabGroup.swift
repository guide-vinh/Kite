/// The TERMTAB checks (`TT.*`): a terminal moved between the panel and the editor area keeps its session, and its
/// place survives a relaunch. Each closes its projects and drops the copy's terminal tab record at the end.
@MainActor
enum TermTabGroup {
    static func checks() -> [any Check] {
        [
            TermTabMoveCheck(), TermTabRestoreCheck(), TermTabModesCheck(), TermTabFullScreenCheck(),
            TermTabMaxRestoreCheck(), TermTabFullScreenRestoreCheck(), TermTabImageLinkCheck(),
        ]
    }
}

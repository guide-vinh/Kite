/// The LC2 checks outside the AI area (Peer 2 of LC2): the "New output" pill and the scrollback keys (`L2.term.*`),
/// single-file open (`L2.sfo.*`) and Run & Problems (`L2.run.*`). Each one makes its own fixture folders under
/// `fixtures/lc2/` (removed afterwards), closes its projects and drops the terminal tab record at the end, and records
/// a window crop plus an AX readout (`L2TermEvidence`) at its decisive moments.
@MainActor
enum L2TermGroup {
    static func checks() -> [any Check] {
        [
            L2PillCheck(),
            L2ScrollKeysCheck(),
            L2OpenInProjectCheck(),
            L2OpenOutsideCheck(),
            L2OpenNoWindowCheck(),
            L2OpenSeveralCheck(),
            L2OpenUnreadableCheck(),
            L2OpenPanelCheck(),
            L2OpenRevealCheck(),
            L2OpenColdCheck(),
            L2RunTasksCheck(),
            L2RunProblemsCheck(),
            L2RunOpenCheck(),
        ]
    }
}

/// The update-relaunch checks (`AR.relaunch`, `UW.wait`; AUTORESUME, UPDATEWAIT): the relaunch as Sparkle runs it,
/// through the copy's Debug-only hook (background mode). Each relaunches the copy without the fixture shell at the end.
@MainActor
enum UpdateRelaunchGroup {
    static func checks() -> [any Check] {
        [AutoResumeRelaunchCheck(), UpdateWaitCheck()]
    }
}

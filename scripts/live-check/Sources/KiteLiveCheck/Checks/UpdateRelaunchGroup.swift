/// The update-relaunch checks (`AR.relaunch`, `UW.wait`; AUTORESUME, UPDATEWAIT): the relaunch as Sparkle runs it,
/// through the copy's Debug-only hook (background mode); `AR.sparkle` through Sparkle's real install from a local feed.
/// Each relaunches the copy without the fixture shell at the end.
@MainActor
enum UpdateRelaunchGroup {
    static func checks() -> [any Check] {
        [AutoResumeRelaunchCheck(), SparkleInstallCheck(), UpdateWaitCheck()]
    }
}

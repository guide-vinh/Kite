import Foundation

/// Durations of the update-relaunch checks (`AR.relaunch`, `UW.wait`).
public extension Timing {
    /// The copy's probe rounds read both stubs' session ids from their pid files and write them to the tabs' record.
    static let updateRelaunchFactsWait: Duration = .seconds(45)
    /// The relaunch marker is in the copy's domain after the hook command.
    static let updateRelaunchMarkerWait: Duration = .seconds(15)
    /// The copy has quit after the relaunch went on (its quit question answered).
    static let updateRelaunchQuitWait: Duration = .seconds(30)
    /// After the relaunch: both restored tabs run the resumed stub (the app waits 1.5 s, then 0.8 s per tab, plus the
    /// shells' start).
    static let updateRelaunchResumeWait: Duration = .seconds(45)
    /// The update question shows after the hook command.
    static let updateQuestionWait: Duration = .seconds(15)
    /// After answering a question, before looking for it again.
    static let updateQuestionAnswerGap: Duration = .seconds(1)
    /// Longer than the app's poll interval (5 s): "Update When They Finish" has probed again at least once.
    static let updateWaitPollMargin: Duration = .seconds(8)
    /// AR.sparkle: Sparkle's window shows a button after the hook's request (the check reads the local feed, or the
    /// download and unarchiving of the local zip end).
    static let sparkleWindowWait: Duration = .seconds(60)
    /// AR.sparkle: between two tries of a Sparkle window button.
    static let sparkleButtonRetry: Duration = .seconds(1)
    /// AR.sparkle: Sparkle's installer replaced the copy and relaunched it after the copy quit.
    static let sparkleRelaunchWait: Duration = .seconds(90)
}

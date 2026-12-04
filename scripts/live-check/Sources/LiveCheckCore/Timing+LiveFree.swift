import Foundation

/// LIVEFREE (`--mode background`).
extension Timing {
    /// How long the harness waits for the copy's answer to one command (`CopyHook`).
    public static let hookReplyWait: Duration = .seconds(5)
    /// LF.terms: how long the launch's Terms sheet may take to show, and to close after Accept.
    public static let liveFreeTermsWait: Duration = .seconds(10)
    /// LF.chat: how long the Chat pane may take to open or close, and the AI tool stub to start.
    public static let liveFreeChatWait: Duration = .seconds(15)
    /// LF.chatsend: how long the stub's echo, the transcript's new prompt or a session state written into the pid
    /// record (read by the copy's facts poll) may take to show.
    public static let chatSendWait: Duration = .seconds(15)
}

extension Timing {
    /// A copy that comes to the front this soon after a harness step was brought there by that step
    /// (`FocusStealPolicy`).
    public static let focusStealWindow: Duration = .seconds(2)
    /// How often the background run reads the frontmost app (`FocusStealWatch`).
    public static let focusStealPoll: Duration = .milliseconds(250)
}

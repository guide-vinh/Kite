import CoreKit

/// Why a terminal tab the user does not see asks for them (step 50 W4); each one may post a notification.
enum TerminalAttentionEvent: Sendable, Equatable {
    /// BEL, on either engine.
    case bell
    /// OSC 9 text or OSC 777 `notify`.
    case message(TerminalAgentMessage)
    /// A command at an integrated shell's prompt ran at least the long-command threshold (Settings → Shell).
    case commandFinished(exitStatus: Int32, seconds: Int)
}

import Foundation

/// The host-facing state of a screen, kept apart from the grid: the host's configuration and the replies waiting
/// for the PTY. RIS keeps it whole (configuration and replies already queued survive a reset).
struct TerminalHostState: Sendable, Equatable {
    var configuration: TerminalEmulatorConfiguration
    var replies: TerminalReplyBuffer

    init(configuration: TerminalEmulatorConfiguration, replyCapacity: Int = TerminalLimits.maxPendingReplyBytes) {
        self.configuration = configuration
        replies = TerminalReplyBuffer(capacity: replyCapacity)
    }
}

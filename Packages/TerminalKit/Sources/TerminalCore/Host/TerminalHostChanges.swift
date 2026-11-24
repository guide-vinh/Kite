import Foundation

/// What the host should act on since the last `TerminalEmulator.takeHostChanges()` (brief T7 round B): a new title,
/// a new working directory, bells and an allowed clipboard write. Taking the changes resets them.
public struct TerminalHostChanges: Sendable, Equatable {
    /// The new title (sanitized, non-empty) when it changed since the last take; the last one wins.
    public var title: String?
    /// True when the title went back to empty since the last take (a title-stack pop of a title saved before any
    /// was set), so the host shows its own default title. A later non-empty title in the same take clears it.
    public var titleCleared: Bool
    /// True when `TerminalEmulator.workingDirectory` changed (OSC 7) since the last take.
    public var workingDirectoryChanged: Bool
    /// BEL controls since the last take.
    public var bellCount: Int
    /// Text a program wrote to the clipboard with OSC 52, only under `OSC52WritePolicy.allow`; the last write wins.
    public var clipboardWrite: String?
    /// OSC 633 payloads (the bytes after `633;`) in arrival order, at most
    /// `TerminalLimits.maxPendingShellIntegrationPayloads` (brief 49 Peer 1). Not decoded: the host holds the nonce.
    public var shellIntegrationPayloads: [[UInt8]]
    /// OSC 9 and OSC 777 payloads in arrival order, at most `TerminalLimits.maxPendingAgentPayloads` (step 50 A3). Not
    /// parsed: TerminalKit parses both engines' payloads the same way.
    public var agentPayloads: [TerminalAgentPayload] = []

    public init(
        title: String? = nil,
        titleCleared: Bool = false,
        workingDirectoryChanged: Bool = false,
        bellCount: Int = 0,
        clipboardWrite: String? = nil,
        shellIntegrationPayloads: [[UInt8]] = []
    ) {
        self.title = title
        self.titleCleared = titleCleared
        self.workingDirectoryChanged = workingDirectoryChanged
        self.bellCount = bellCount
        self.clipboardWrite = clipboardWrite
        self.shellIntegrationPayloads = shellIntegrationPayloads
    }
}

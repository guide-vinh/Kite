import Foundation

/// The host-facing state of a screen, kept apart from the grid: the host's configuration, the replies waiting for
/// the PTY, the title and its stack, the OSC 7 working directory, the changes the host has not taken yet and the
/// clipboard counters. RIS keeps it whole except the title stack, which it empties (the title itself stays).
struct TerminalHostState: Sendable, Equatable {
    var configuration: TerminalEmulatorConfiguration
    var replies: TerminalReplyBuffer
    /// The window title, sanitized; empty until a program sets one.
    private(set) var title = ""
    /// Titles saved by `CSI 22 t`, oldest first, at most `TerminalLimits.maxTitleStackDepth`.
    private(set) var titleStack: [String] = []
    /// The OSC 7 working directory (an absolute path, stored only, never opened).
    private(set) var workingDirectory: String?
    /// Changes since the host last took them.
    private(set) var changes = TerminalHostChanges()
    /// OSC 52 reads refused (all of them, TE-SEC-02).
    var blockedClipboardReadCount = 0
    /// OSC 52 writes refused by `OSC52WritePolicy.deny`.
    var blockedClipboardWriteCount = 0

    init(configuration: TerminalEmulatorConfiguration, replyCapacity: Int = TerminalLimits.maxPendingReplyBytes) {
        self.configuration = configuration
        replies = TerminalReplyBuffer(capacity: replyCapacity)
    }

    /// Sets the title to `sanitized` (already sanitized). An empty title is a change only when a title was shown.
    mutating func setTitle(_ sanitized: String) {
        guard !sanitized.isEmpty else {
            if !title.isEmpty {
                title = ""
                changes.title = nil
                changes.titleCleared = true
            }
            return
        }
        title = sanitized
        changes.title = sanitized
        changes.titleCleared = false
    }

    /// `CSI 22 t`: saves the title; a full stack drops its oldest entry first.
    mutating func pushTitle() {
        if titleStack.count >= TerminalLimits.maxTitleStackDepth {
            titleStack.removeFirst(titleStack.count - TerminalLimits.maxTitleStackDepth + 1)
        }
        titleStack.append(title)
    }

    /// `CSI 23 t`: restores the last saved title (a title change); does nothing on an empty stack.
    mutating func popTitle() {
        guard let saved = titleStack.popLast() else {
            return
        }
        setTitle(saved)
    }

    /// RIS: the title stack is emptied; the title is kept.
    mutating func clearTitleStack() {
        titleStack = []
    }

    /// OSC 7: a new working directory (already checked); a change only when it differs.
    mutating func setWorkingDirectory(_ path: String) {
        guard path != workingDirectory else {
            return
        }
        workingDirectory = path
        changes.workingDirectoryChanged = true
    }

    /// An OSC 633 payload for the host; dropped once `TerminalLimits.maxPendingShellIntegrationPayloads` wait.
    mutating func queueShellIntegration(_ payload: [UInt8]) {
        guard changes.shellIntegrationPayloads.count < TerminalLimits.maxPendingShellIntegrationPayloads else {
            return
        }
        changes.shellIntegrationPayloads.append(payload)
    }

    /// An OSC 9 or 777 payload for the host; dropped once `TerminalLimits.maxPendingAgentPayloads` wait.
    mutating func queueAgentPayload(_ payload: TerminalAgentPayload) {
        guard changes.agentPayloads.count < TerminalLimits.maxPendingAgentPayloads else {
            return
        }
        changes.agentPayloads.append(payload)
    }

    mutating func noteBell() {
        changes.bellCount += 1
    }

    /// An OSC 52 write allowed by the policy; the last one wins.
    mutating func noteClipboardWrite(_ text: String) {
        changes.clipboardWrite = text
    }

    /// The changes since the last take; resets them.
    mutating func takeChanges() -> TerminalHostChanges {
        defer { changes = TerminalHostChanges() }
        return changes
    }
}

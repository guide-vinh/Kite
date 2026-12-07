import Foundation

/// What the harness tells a running stub through its cue file (`AgentStubLayout.cueFile(name:)`): one line
/// "<sequence> <cue>"; the stub acts once per new sequence number (so writing the same cue again also acts).
public enum AgentStubCue: String, CaseIterable, Sendable {
    /// Title with the busy glyph, a working line.
    case busy
    /// Title with the idle glyph (Claude) or the bare name (Codex), an idle line.
    case idle
    /// The permission question and a bell (Kite's "needs you" when the tab is not seen).
    case wait
    /// The stub prints its exit line and ends with status 0.
    case quit
    /// From now on the stub prints every key it reads, and `AgentStubScript.returnMark` for a Return (HUB.dash: a
    /// draft typed at the prompt shows, and whether a Return came with it).
    case echo
    /// CHATSEND: from now on the stub sets bracketed paste mode (`CSI ?2004h`, as Claude Code does), prints every key
    /// it reads, and marks a paste's start and end, each line break inside it and a Return after it
    /// (`AgentStubScript.pasteStartMark` …); an Escape that starts no paste marker still ends the stub.
    case paste
    /// Account usage, as Claude Code does it after an API response: the stub runs the status line command of its
    /// `--settings` file with the JSON on standard input and prints what it shows (`AgentStubUsage`).
    case usage
    case usageNear
    case usageWeek
    /// A 5-hour window that resets `AgentStubUsage.shortWindowSeconds` later.
    case usageReset

    /// The cue file's whole text for `sequence`.
    public func fileText(sequence: Int) -> String {
        "\(sequence) \(rawValue)\n"
    }
}

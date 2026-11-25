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

    /// The cue file's whole text for `sequence`.
    public func fileText(sequence: Int) -> String {
        "\(sequence) \(rawValue)\n"
    }
}

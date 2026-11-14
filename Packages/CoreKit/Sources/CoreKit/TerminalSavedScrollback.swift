import Foundation

/// The output a terminal tab had when it was saved (FR-TERM-25): plain text and the moment it was saved. A restored
/// tab shows the text above its new shell's first prompt, under a dim "Restored <saved date, time>" line.
public struct TerminalSavedScrollback: Sendable, Equatable {
    /// Plain text (the session removes every control character but `\n` before showing it).
    public let text: String
    /// When the output was saved (project close or app quit), shown in the separator line.
    public let savedAt: Date

    public init(text: String, savedAt: Date) {
        self.text = text
        self.savedAt = savedAt
    }
}

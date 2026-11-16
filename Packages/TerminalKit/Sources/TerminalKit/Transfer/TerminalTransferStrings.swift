import Foundation

/// The strings of drops and pastes on a terminal (`Resources/Localizable.xcstrings`, English + Vietnamese; step 50
/// A8).
enum TerminalTransferStrings {
    /// The bundle holding the catalog (TerminalKit's resources).
    static var bundle: Bundle {
        .module
    }

    /// Every key of this group (the localization test checks the catalog against the keys of every group).
    static let keys = ["terminal.paste.imageHint"]

    /// Shown, and announced to VoiceOver, after ⌘V of an image in a tab where neither Claude Code nor Codex runs.
    static var imageHint: String {
        String(
            localized: "terminal.paste.imageHint",
            defaultValue: "Images can only be pasted into Claude Code or Codex: press ⌃V there",
            bundle: .module
        )
    }
}

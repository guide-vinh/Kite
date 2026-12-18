import Foundation
import TerminalKit

/// The text the Chat composer pastes at Claude Code's prompt (CHATIMAGE): the message, then a blank line, then each
/// image's path as one shell word (escaped as the terminal types a dropped file, `TerminalShellEscaping`), separated by
/// one space. Claude Code reads an image file named by its path in a prompt. Pure; nothing here is logged.
enum ChatComposerPayload {
    /// Between the message and the paths.
    static let pathsSeparator = "\n\n"

    /// The pasted text; `nil` when there is neither a message nor an image.
    static func text(message: String?, imagePaths: [String]) -> String? {
        let paths = imagePaths.map(TerminalShellEscaping.escaped(path:))
            .joined(separator: TerminalShellEscaping.separator)
        let parts = [message, paths.isEmpty ? nil : paths].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: pathsSeparator)
    }
}

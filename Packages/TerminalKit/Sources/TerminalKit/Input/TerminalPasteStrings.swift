import Foundation

/// The paste dialogs' strings (`Resources/Localizable.xcstrings`, English + Vietnamese; brief T11 B).
enum TerminalPasteStrings {
    /// The bundle holding the catalog (TerminalKit's resources).
    static var bundle: Bundle {
        .module
    }

    /// Every key of the catalog (the localization test checks the catalog against this list).
    static let keys = [
        "terminal.paste.confirm.title", "terminal.paste.confirm.message", "terminal.paste.confirm.paste",
        "terminal.paste.confirm.cancel", "terminal.paste.tooLarge.title", "terminal.paste.tooLarge.message",
        "terminal.paste.tooLarge.ok",
    ]

    static var confirmTitle: String {
        String(localized: "terminal.paste.confirm.title", defaultValue: "Paste into the terminal?", bundle: .module)
    }

    /// Plural-aware: the line count of the pasted text.
    static func confirmMessage(lineCount: Int) -> String {
        String(
            localized: "terminal.paste.confirm.message",
            defaultValue: "The text has \(lineCount) lines. Each line may run as a command when pasted.",
            bundle: .module
        )
    }

    static var confirmPaste: String {
        String(localized: "terminal.paste.confirm.paste", defaultValue: "Paste", bundle: .module)
    }

    static var confirmCancel: String {
        String(localized: "terminal.paste.confirm.cancel", defaultValue: "Cancel", bundle: .module)
    }

    static var tooLargeTitle: String {
        String(localized: "terminal.paste.tooLarge.title", defaultValue: "Text too large to paste", bundle: .module)
    }

    /// The sizes are formatted for the user's locale (`ByteCountFormatter`).
    static func tooLargeMessage(byteCount: Int, limit: Int) -> String {
        let size = ByteCountFormatter.string(fromByteCount: Int64(byteCount), countStyle: .file)
        let maximum = ByteCountFormatter.string(fromByteCount: Int64(limit), countStyle: .file)
        return String(
            localized: "terminal.paste.tooLarge.message",
            defaultValue: "The text is \(size), over the \(maximum) paste limit. Nothing was pasted.",
            bundle: .module
        )
    }

    static var tooLargeOK: String {
        String(localized: "terminal.paste.tooLarge.ok", defaultValue: "OK", bundle: .module)
    }
}

import Foundation

/// The SF Symbol on an editor tab chip, from the file's extension (Floating Glass spec §7): `swift` for Swift, tinted
/// in the code colour on the selected chip; `doc.text` for text, Markdown and configuration files; `doc` otherwise.
enum EditorTabGlyph: Sendable, Equatable {
    case swift
    case text
    case other

    /// Lowercased extensions shown as text files.
    static let textExtensions: Set<String> = [
        "md", "markdown", "txt", "text", "yml", "yaml", "json", "toml", "plist", "xml", "csv", "log", "ini", "cfg",
        "conf", "xcstrings", "strings", "rtf",
    ]

    init(fileURL: URL) {
        let pathExtension = fileURL.pathExtension.lowercased()
        if pathExtension == "swift" {
            self = .swift
        } else if Self.textExtensions.contains(pathExtension) {
            self = .text
        } else {
            self = .other
        }
    }

    var symbolName: String {
        switch self {
        case .swift: SymbolName.tabSwiftFile
        case .text: SymbolName.tabTextFile
        case .other: SymbolName.tabOtherFile
        }
    }

    /// Whether the selected chip tints the glyph with the code colour (`SyntaxString`); others stay secondary.
    var hasCodeTint: Bool {
        self == .swift
    }
}

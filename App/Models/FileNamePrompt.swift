import CoreKit
import Foundation

/// The name sheet of New File…, New Folder… and Rename…: what it creates or renames, and the typed name with its
/// live validation (`FileNameValidator`, the same rules the file operation service applies).
struct FileNamePrompt: Equatable, Identifiable, Sendable {
    enum Kind: Equatable, Sendable {
        case newFile
        case newFolder
        /// Renames `item` (a folder when `isFolder`) in its own folder.
        case rename(item: URL, isFolder: Bool)
    }

    let id = UUID()
    let kind: Kind
    /// Where the item is created, or the folder that holds the item being renamed.
    let folder: URL
    /// The typed name.
    var text: String
    /// Set once the user edited the name or tried to confirm, so an empty new sheet does not open with an error.
    var showsValidation = false

    init(kind: Kind, folder: URL, text: String = "") {
        self.kind = kind
        self.folder = folder
        self.text = text
    }

    var isValid: Bool {
        FileNameValidator.isValid(text)
    }

    /// The reason the name can't be used, once validation is shown; `nil` for a valid name. The sheet reads it in its
    /// `\.locale`'s language.
    var validationError: FileSystemError? {
        guard showsValidation, !isValid else {
            return nil
        }
        return .invalidName(text)
    }

    /// For Rename: the part of the name to preselect, the name without its extension (the whole name for a folder,
    /// a dotfile such as `.env`, or a name without an extension).
    var baseNameRange: Range<String.Index> {
        guard case let .rename(_, isFolder) = kind, !isFolder,
              let dot = text.lastIndex(of: "."), dot != text.startIndex
        else {
            return text.startIndex ..< text.endIndex
        }
        return text.startIndex ..< dot
    }
}

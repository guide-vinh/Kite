import CoreKit
import EditorKit
import Foundation

/// The file open in a workspace's editor: its text (`buffer`, which owns the undo history), how it is stored on disk
/// and what the editor knows about the disk copy.
struct EditorDocument: Sendable, Equatable {
    /// The file as selected (a symbolic link stays the link; saving writes its target). Follows a rename of the file
    /// or a folder above it made in this window (`EditorViewModel.documentMoved(from:to:)`; the open tab follows it).
    var url: URL
    let buffer: EditorBuffer
    let language: SyntaxLanguage
    /// Encoding, byte order mark and line endings to write back on save.
    var format: TextFileFormat
    /// The disk copy the buffer was loaded from, last saved to, or chose to overwrite (Keep Mine).
    var fingerprint: FileFingerprint
    /// Why the file is read-only; `nil` when it is editable.
    var readOnlyReason: ReadOnlyReason?
    /// The file was deleted on disk while open: the text is kept and Save is disabled.
    var isDeletedOnDisk = false
    /// The disk copy changed while the buffer had unsaved changes: the "changed on disk" banner asks Reload or
    /// Keep Mine. Holds the new disk copy's fingerprint.
    var pendingExternalChange: FileFingerprint?

    var isReadOnly: Bool {
        readOnlyReason != nil
    }

    /// Syntax colors are off above the editable size (huge read-only files stay fast).
    var highlightsSyntax: Bool {
        readOnlyReason != .tooLargeToEdit
    }

    /// The header's notice: deleted on disk first, then the read-only reason.
    var headerNotice: EditorNotice? {
        if isDeletedOnDisk {
            return .deletedOnDisk
        }
        switch readOnlyReason {
        case .tooLargeToEdit: return .readOnlyTooLarge(limit: Limits.maxEditableFileSize)
        case .notWritable: return .readOnlyNotWritable
        case nil: return nil
        }
    }

    static func == (lhs: EditorDocument, rhs: EditorDocument) -> Bool {
        lhs.url == rhs.url && lhs.buffer === rhs.buffer && lhs.language == rhs.language && lhs.format == rhs.format
            && lhs.fingerprint == rhs.fingerprint && lhs.readOnlyReason == rhs.readOnlyReason
            && lhs.isDeletedOnDisk == rhs.isDeletedOnDisk && lhs.pendingExternalChange == rhs.pendingExternalChange
    }
}

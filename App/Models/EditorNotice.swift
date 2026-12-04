import Foundation

/// A notice the main area shows about the selected file: instead of the editor (binary, too large, not found) or in
/// the editor header (read-only, deleted on disk).
enum EditorNotice: Sendable, Equatable {
    /// Not text: Get Info is shown instead.
    case binary
    /// A file with an image extension that ImageIO cannot decode (damaged or an unsupported variant, AUDIT3 IM2): Get
    /// Info is shown with this reason and Reveal in Finder, instead of the plain binary notice.
    case imageUndecodable
    /// Larger than `limit` bytes (`Limits.maxLoadableFileSize`): not loaded; Get Info is shown instead.
    case tooLarge(limit: Int64)
    /// The file does not exist (e.g. a deleted file selected in the Changes list).
    case notFound
    /// Open read-only because it is larger than `limit` bytes (`Limits.maxEditableFileSize`).
    case readOnlyTooLarge(limit: Int64)
    /// Open read-only because the user may not write the file.
    case readOnlyNotWritable
    /// Deleted on disk while open: the text is kept, Save is disabled.
    case deletedOnDisk

    /// Whether the notice replaces the editor (the file's text is not shown).
    var replacesEditor: Bool {
        switch self {
        case .binary, .imageUndecodable, .tooLarge, .notFound: true
        case .readOnlyTooLarge, .readOnlyNotWritable, .deletedOnDisk: false
        }
    }

    /// The notice text, from the `Editor` table.
    func message(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case .binary:
            String(localized: "editor.notice.binary", table: "Editor", bundle: bundle, locale: locale)
        case .imageUndecodable:
            String(localized: "editor.notice.imageUndecodable", table: "Editor", bundle: bundle, locale: locale)
        case let .tooLarge(limit):
            String(
                localized: "editor.notice.tooLarge",
                defaultValue: "\(Self.size(limit, locale: locale))",
                table: "Editor", bundle: bundle, locale: locale
            )
        case .notFound:
            String(localized: "editor.notice.notFound", table: "Editor", bundle: bundle, locale: locale)
        case let .readOnlyTooLarge(limit):
            String(
                localized: "editor.notice.readOnlyTooLarge",
                defaultValue: "\(Self.size(limit, locale: locale))",
                table: "Editor", bundle: bundle, locale: locale
            )
        case .readOnlyNotWritable:
            String(localized: "editor.notice.readOnlyNotWritable", table: "Editor", bundle: bundle, locale: locale)
        case .deletedOnDisk:
            String(localized: "editor.notice.deletedOnDisk", table: "Editor", bundle: bundle, locale: locale)
        }
    }

    /// A size limit in the units the file sizes use (`FileSizeText`: "2 MB").
    private static func size(_ bytes: Int64, locale: Locale) -> String {
        FileSizeText.string(bytes, locale: locale)
    }
}

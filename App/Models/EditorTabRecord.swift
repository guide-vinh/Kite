import Foundation

/// One remembered editor tab: its file, whether it was the preview tab, its soft wrap, its Markdown preview and its
/// pane.
struct EditorTabRecord: Codable, Sendable, Equatable {
    let url: URL
    let isPreview: Bool
    /// The tab's View > Soft Wrap choice; `nil` (also in records written before it existed) follows the default.
    var wrapsLines: Bool?
    /// `true` when the tab showed its Markdown preview (View > Markdown Preview); `nil` otherwise and in older
    /// records, so a record without the preview is written as before.
    var showsMarkdownPreview: Bool?
    /// `true` when the tab was in the editor area's secondary (right) pane (SPLIT); `nil` otherwise and in older
    /// records (the primary pane).
    var isInSecondaryPane: Bool?
}

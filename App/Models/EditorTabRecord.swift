import Foundation

/// One remembered editor tab: its file and whether it was the preview tab.
struct EditorTabRecord: Codable, Sendable, Equatable {
    let url: URL
    let isPreview: Bool
}

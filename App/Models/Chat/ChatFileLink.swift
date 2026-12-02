import Foundation

/// A file a chat row names that exists under the tab's working folder: where a click opens Kite's editor.
struct ChatFileLink: Equatable, Sendable, Hashable {
    let url: URL
    /// 1-based line, when the text named one (`path:48`).
    let line: Int?
}

import Foundation

/// Decides what a clicked Markdown link does (pure). Links act only on click; nothing is fetched to decide.
/// - `http`/`https` with a host and `mailto` with an address: `.external` (asked first).
/// - A relative path, a `/`-rooted path (from the project folder) or a `file:` URL inside the project: `.file`; outside
///   the project: `.ignored`. A fragment after a file path is dropped (the file opens at its top).
/// - `#anchor` alone: `.anchor`.
/// - Every other scheme (`javascript:`, `ftp:`, `data:`, app schemes…): `.ignored`.
enum MarkdownLinkRouter {
    static let webSchemes: Set<String> = ["http", "https"]
    static let mailScheme = "mailto"

    static func target(for link: URL, document: URL, project: URL) -> MarkdownLinkTarget {
        if let scheme = link.scheme?.lowercased() {
            return target(scheme: scheme, link: link, project: project)
        }
        let path = link.path(percentEncoded: false)
        guard link.host(percentEncoded: false) == nil else {
            return .ignored // `//host/path`: a network path without a scheme.
        }
        guard !path.isEmpty else {
            let fragment = link.fragment(percentEncoded: false) ?? ""
            return fragment.isEmpty ? .ignored : .anchor(fragment)
        }
        let file = PreviewPathContainment.resolve(path, document: document, project: project)
        return PreviewPathContainment.contains(file, in: project) ? .file(file) : .ignored
    }

    private static func target(scheme: String, link: URL, project: URL) -> MarkdownLinkTarget {
        if webSchemes.contains(scheme) {
            return link.host(percentEncoded: false)?.isEmpty == false ? .external(link) : .ignored
        }
        if scheme == mailScheme {
            return link.path(percentEncoded: false).isEmpty ? .ignored : .external(link)
        }
        if link.isFileURL {
            let file = link.standardizedFileURL
            return PreviewPathContainment.contains(file, in: project) ? .file(file) : .ignored
        }
        return .ignored
    }
}

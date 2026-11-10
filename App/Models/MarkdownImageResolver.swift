import Foundation

/// Where a Markdown image's destination points (pure): a local file the preview may load, or why it may not. Only a
/// relative path, a `/`-rooted path (from the project folder) or a `file:` URL that stays inside the project is
/// local; every scheme besides `file` (`http`, `https`, `data`…) is remote and never loaded.
enum MarkdownImageResolver {
    static func resolve(_ source: String, document: URL, project: URL) -> Result<URL, MarkdownImageProblem> {
        let file: URL
        if let url = URL(string: source), let scheme = url.scheme {
            guard scheme.lowercased() == "file", url.isFileURL else {
                return .failure(.remote)
            }
            file = url.standardizedFileURL
        } else if URL(string: source)?.host(percentEncoded: false) != nil {
            return .failure(.remote) // `//host/path`: a network path without a scheme.
        } else {
            let path = URL(string: source)?.path(percentEncoded: false) ?? source
            guard !path.isEmpty else {
                return .failure(.unreadable)
            }
            file = PreviewPathContainment.resolve(path, document: document, project: project)
        }
        return PreviewPathContainment.contains(file, in: project) ? .success(file) : .failure(.outsideProject)
    }
}

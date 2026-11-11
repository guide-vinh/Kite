import CoreKit
import EditorKit
import Foundation

/// Images in the Markdown preview: only a local file inside the project (`MarkdownImageResolver`, then again with
/// symbolic links resolved, off the main actor) within `Limits.markdownImages` is decoded and shown; a remote image is
/// never loaded. Each destination is loaded once per preview and kept.
extension MarkdownPreviewViewModel {
    /// The state of `image` (`.loading` until `loadImage(_:)` decided).
    func state(of image: MarkdownImage) -> MarkdownImageState {
        images[image.source] ?? .loading
    }

    /// Decides and loads `image` once (called by the image's view when it appears).
    func loadImage(_ image: MarkdownImage) async {
        let source = image.source
        guard images[source] == nil, let document = editor.document?.url else {
            return
        }
        switch MarkdownImageResolver.resolve(source, document: document, project: project) {
        case let .failure(problem):
            images[source] = .notLoaded(problem)
        case let .success(url):
            images[source] = .loading
            images[source] = await Self.load(url, project: project, loader: services.images)
        }
    }

    /// Loads `url` off the main actor after checking that its real path (symbolic links resolved) is in the project.
    private nonisolated static func load(
        _ url: URL,
        project: URL,
        loader: any ImageFileLoading
    ) async -> MarkdownImageState {
        guard PreviewPathContainment.containsResolvingLinks(url, in: project) else {
            return .notLoaded(.outsideProject)
        }
        let real = url.resolvingSymlinksInPath()
        switch await loader.load(real, limits: Limits.markdownImages) {
        case let .image(decoded): return .loaded(decoded)
        case .tooLarge: return .notLoaded(.tooLarge)
        case .undecodable, .unreadable: return .notLoaded(.unreadable)
        }
    }
}

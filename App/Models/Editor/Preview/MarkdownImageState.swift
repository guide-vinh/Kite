import CoreKit

/// One Markdown image in the preview: still loading, shown, or not loaded (and why).
enum MarkdownImageState: Equatable, Sendable {
    case loading
    case loaded(DecodedImage)
    case notLoaded(MarkdownImageProblem)
}

import Foundation

/// Links in the Markdown preview act only on click (`MarkdownLinkRouter`): a project file opens in Kite, `#anchor`
/// scrolls the preview, `http`/`https`/`mailto` ask first ("Open example.org in your browser?") and only Open hands
/// the link to the system; anything else does nothing.
extension MarkdownPreviewViewModel {
    /// A link in the preview was clicked. A project file opens once its real path is checked (symbolic links
    /// resolved, off the main actor): the returned task (awaited by tests) opens it, or does nothing when the link
    /// leaves the project.
    @discardableResult
    func linkClicked(_ link: URL) -> Task<Void, Never>? {
        guard let document = editor.document?.url else {
            return nil
        }
        switch MarkdownLinkRouter.target(for: link, document: document, project: project) {
        case let .file(url):
            return openLinkedFile(url)
        case let .anchor(anchor):
            scrollRequest = anchor.lowercased()
        case let .external(url):
            externalLinkPrompt = ExternalLinkPrompt(url: url)
        case .ignored:
            break
        }
        return nil
    }

    /// Open in the external-link question: the system opens the link.
    func confirmExternalLink() {
        guard let prompt = externalLinkPrompt else {
            return
        }
        externalLinkPrompt = nil
        services.externalURLs.open(prompt.url)
    }

    /// Cancel in the external-link question: nothing opens.
    func cancelExternalLink() {
        externalLinkPrompt = nil
    }

    private func openLinkedFile(_ url: URL) -> Task<Void, Never> {
        let project = project
        return Task { [weak self] in
            guard await Self.isInsideProject(url, project: project) else {
                return
            }
            self?.onOpenFile?(url)
        }
    }

    private nonisolated static func isInsideProject(_ url: URL, project: URL) async -> Bool {
        PreviewPathContainment.containsResolvingLinks(url, in: project)
    }
}

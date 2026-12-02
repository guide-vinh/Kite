import CoreKit
import Foundation

/// File links and images of rows (CHATVIEW, design §5): mentions in assistant texts and tool paths that name an
/// existing file under the session's folder become links (checked off the main actor); a click opens Kite's editor
/// at the line. Images open in the image viewer decoded at full size; nothing is written to disk.
extension ChatViewModel {
    /// Checks the paths of `changed` rows off the main actor, then shows their links (each change is one pass).
    func resolveLinks(in changed: [ChatItem]) {
        guard let folder = workingFolder, !changed.isEmpty else {
            return
        }
        let resolver = ChatFileLinkResolver(workingFolder: folder, isFile: services.isFile)
        let work = changed.compactMap(ChatLinkWork.init)
        guard !work.isEmpty else {
            return
        }
        let previous = linkTask
        linkTask = Task { [weak self] in
            await previous?.value
            let found = await Task.detached(priority: .utility) {
                work.map { $0.resolve(with: resolver) }
            }.value
            guard !Task.isCancelled else {
                return
            }
            self?.show(found)
        }
    }

    /// A click on a link of an assistant text: a file link (`ChatLinkedMarkdown.scheme`) opens the file; any other
    /// link (web, mail) opens nothing in V1.
    func linkClicked(_ url: URL, in id: ChatItem.ID) {
        guard let text = ChatLinkedMarkdown.pathText(of: url), let link = linkedTexts[id]?.links[text] else {
            return
        }
        openFile(link)
    }

    func openFile(_ link: ChatFileLink) {
        onOpenFile?(link)
    }

    /// Decodes `key` at full size off the main actor and shows it in the image viewer. Returns the task (tests).
    @discardableResult
    func openImage(_ key: ChatImageKey, name: String) -> Task<Void, Never> {
        let reader = reader
        let services = services
        return Task { [weak self] in
            let result: ImageFileLoadResult
            switch key {
            case let .transcript(ref):
                do throws(ChatTranscriptError) {
                    guard let reader else {
                        throw .contentUnavailable
                    }
                    let data = try await reader.imageData(ref)
                    result = await services.imageData.decode(data, maxPixelSize: nil, limits: Limits.chatViewerImages)
                } catch {
                    result = .unreadable
                }
            case let .file(url):
                result = await services.imageFiles.load(url, limits: Limits.chatViewerImages)
            }
            guard case let .image(decoded) = result else {
                self?.services.logger.info("Chat: an image could not be opened in the viewer")
                return
            }
            self?.onOpenImage?(decoded, name)
        }
    }

    private func show(_ found: [ChatLinkWork.Result]) {
        for result in found where indexByID[result.id] != nil {
            switch result.kind {
            case let .text(linked):
                guard linked.links.isEmpty == false, linkedTexts[result.id] != linked else {
                    continue
                }
                linkedTexts[result.id] = linked
            case let .tool(link):
                guard let link, toolLinks[result.id] != link else {
                    continue
                }
                toolLinks[result.id] = link
            }
            bump(result.id)
        }
    }
}

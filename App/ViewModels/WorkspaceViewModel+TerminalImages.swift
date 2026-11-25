import CoreKit
import Foundation
import TerminalKit

/// The terminal's image viewer (G11, FR-TERM-100…102). A printed image path the user ⌘-clicked or picked in the
/// context menu arrives as a `TerminalImageRequest` (`TerminalEditorLinkRouter`): the viewer opens on it at once, then
/// takes the other images that tab printed, read from its scrollback off the main actor, for ←/→. Quick Look on an
/// existing file goes to the system panel; on a missing one the viewer says it is missing. Open Last Image in
/// Terminal Output opens the newest image the focused tab printed. Nothing opens without the user's click or key.
extension WorkspaceViewModel {
    static func makeImageViewer(services: WorkspaceServices) -> TerminalImageViewerViewModel {
        let textFiles = services.textFiles
        return TerminalImageViewerViewModel(
            images: services.previews.images,
            fingerprint: { url in
                // `try?`: a file whose status cannot be read counts as missing; the viewer then says so.
                await (try? textFiles.fingerprint(of: url)) ?? nil
            },
            quickLook: services.previews.quickLook,
            logger: services.logger
        )
    }

    /// Closing the viewer gives the keyboard back to the selected tab's terminal.
    func connectImageViewer() {
        imageViewer.onClose = { [weak toolWindows] in
            toolWindows?.requestFocus(.terminal)
        }
    }

    /// Shows `request`; returns the task that reads the tab's other images (tests wait on it), `nil` when none runs.
    @discardableResult
    func showTerminalImage(_ request: TerminalImageRequest) -> Task<Void, Never>? {
        if request.action == .quickLook, request.fileExists {
            services.previews.quickLook.preview([request.fileURL], at: 0)
            return nil
        }
        imageViewer.show([request.fileURL], at: 0)
        guard request.fileExists,
              let session = terminal.tabs.first(where: { $0.session?.id == request.sessionID })?.session
        else {
            return nil
        }
        return Task { [weak self] in
            guard let self else {
                return
            }
            let files = await printedImages(of: session)
            imageViewer.takeFiles(files, around: request.fileURL)
        }
    }

    /// Open Last Image in Terminal Output: the newest image the focused tab printed, or the viewer's "no image"
    /// message.
    @discardableResult
    func openLastTerminalImage() -> Task<Void, Never>? {
        guard let session = terminal.focusedTab?.session else {
            return nil
        }
        return Task { [weak self] in
            guard let self else {
                return
            }
            let files = await printedImages(of: session)
            if files.isEmpty {
                imageViewer.showMessage(.noImages)
            } else {
                imageViewer.show(files, at: files.count - 1)
            }
        }
    }

    /// The existing images `session` printed, oldest first (`TerminalPrintedImages`), within `Limits`.
    private func printedImages(of session: any TerminalSession) async -> [URL] {
        let text = await session.scrollbackText(
            maxLines: Limits.terminalImageScanLines, maxBytes: Limits.terminalImageScanBytes
        )
        let folders = await TerminalPrintedImages.Folders(
            shellFolder: session.shellWorkingDirectory(), projectRoot: project.url,
            home: FileManager.default.homeDirectoryForCurrentUser
        )
        return await TerminalPrintedImages.files(in: text, folders: folders)
    }
}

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

    /// Closing the panel's viewer gives the keyboard back to the selected tab's terminal; closing the tab viewer
    /// closes its tab, and the tab shown next takes the keyboard.
    func connectImageViewer() {
        imageViewer.onClose = { [weak toolWindows] in
            toolWindows?.requestFocus(.terminal)
        }
        tabImageViewer.onClose = { [weak editorTabs] in
            Task { @MainActor in
                await editorTabs?.imageViewerClosed()
                editorTabs?.focusActiveEditor()
            }
        }
    }

    /// Shows `request`; returns the task that opens the viewer's tab and reads the tab's other images (tests wait on
    /// it), `nil` when none runs. From a terminal in the editor area (Tabs mode, or one moved there) the panel's viewer
    /// would be hidden: `tabImageViewer` shows it as an editor tab instead, with the same ← / → and messages (ADR
    /// 2026-12-05 terminal-image-links-in-tabs-mode).
    @discardableResult
    func showTerminalImage(_ request: TerminalImageRequest) -> Task<Void, Never>? {
        if request.action == .quickLook, request.fileExists {
            services.previews.quickLook.preview([request.fileURL], at: 0)
            return nil
        }
        let tab = terminal.tabs.first { $0.session?.id == request.sessionID }
        let inEditorArea = tab?.isInEditorArea == true || terminal.showsTerminalsAsTabs
        let viewer = shownViewer(inEditorArea: inEditorArea)
        viewer.show([request.fileURL], at: 0)
        let session = request.fileExists ? tab?.session : nil
        guard inEditorArea || session != nil else {
            return nil
        }
        return Task { [weak self] in
            guard let self else {
                return
            }
            if inEditorArea {
                await editorTabs.openImageViewer(viewer, url: request.fileURL)
            }
            if let session {
                let files = await printedImages(of: session)
                viewer.takeFiles(files, around: request.fileURL)
            }
        }
    }

    /// Open Last Image in Terminal Output: the newest image the focused tab printed, or the viewer's "no image"
    /// message; for a terminal in the editor area, in the viewer's editor tab.
    @discardableResult
    func openLastTerminalImage() -> Task<Void, Never>? {
        guard let tab = terminal.focusedTab, let session = tab.session else {
            return nil
        }
        let inEditorArea = tab.isInEditorArea || terminal.showsTerminalsAsTabs
        let viewer = shownViewer(inEditorArea: inEditorArea)
        return Task { [weak self] in
            guard let self else {
                return
            }
            let files = await printedImages(of: session)
            if files.isEmpty {
                viewer.showMessage(.noImages)
            } else {
                viewer.show(files, at: files.count - 1)
            }
            if inEditorArea {
                await editorTabs.openImageViewer(viewer, url: files.last ?? project.url)
            }
        }
    }

    /// A Chat row's image (CHATVIEW): in the viewer of the Chat's terminal, the panel's or, in the editor area (Tabs
    /// mode), the viewer tab's (CROSSMODE F5). Returns the task that opens the tab, `nil` for the panel.
    @discardableResult
    func showChatImage(_ image: DecodedImage, name: String) -> Task<Void, Never>? {
        let inEditorArea = terminal.actingTab?.isInEditorArea == true || terminal.showsTerminalsAsTabs
        let viewer = shownViewer(inEditorArea: inEditorArea)
        viewer.showImage(image, name: name)
        guard inEditorArea else {
            return nil
        }
        return Task { [weak self] in
            guard let self else {
                return
            }
            await editorTabs.openImageViewer(viewer, url: project.url)
        }
    }

    /// The viewer the user sees for a terminal in the editor area (the viewer tab) or in the panel. The panel's viewer
    /// shows the panel first, and restores a maximized editor area, so it never opens hidden (CROSSMODE F5).
    private func shownViewer(inEditorArea: Bool) -> TerminalImageViewerViewModel {
        if inEditorArea {
            return tabImageViewer
        }
        toolWindows.show(.terminal)
        return imageViewer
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

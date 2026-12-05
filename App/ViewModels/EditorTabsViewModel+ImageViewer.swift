import Foundation

/// The image viewer tab (IMGLINK, ADR 2026-12-05 terminal-image-links-in-tabs-mode): at most one per window, showing
/// the image viewer of the terminals in the editor area (Tabs mode), where the panel and its viewer are hidden.
extension EditorTabsViewModel {
    /// The image viewer tab, if one is open.
    var imageViewerTab: EditorTab? {
        tabs.first { $0.imageViewer != nil }
    }

    /// Shows `viewer` in its tab: the open one is activated, else a new tab opens in the focused pane, after its
    /// active tab. `url` is the image it opens on (the project folder when it opens on a message).
    func openImageViewer(_ viewer: TerminalImageViewerViewModel, url: URL) async {
        if let existing = imageViewerTab {
            await activate(existing.id)
            return
        }
        let tab = EditorTab(url: url, isPreview: false, editor: makeEditor(), imageViewer: viewer)
        insert(tab)
        await activate(tab.id)
    }

    /// The viewer was closed (its Close button, Esc): its tab goes too.
    func imageViewerClosed() async {
        if let tab = imageViewerTab {
            await remove([tab])
        }
    }
}

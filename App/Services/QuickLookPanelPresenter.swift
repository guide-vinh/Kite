import AppKit
import CoreKit
import Quartz

/// `QuickLookPresenting` backed by the system's `QLPreviewPanel` (G11): this object is the panel's data source while
/// it shows Kite's files. The panel is the system's one shared window; Kite only hands it local file URLs.
@MainActor
final class QuickLookPanelPresenter: NSObject, QuickLookPresenting, QLPreviewPanelDataSource {
    private var files: [URL] = []

    func preview(_ files: [URL], at index: Int) {
        guard !files.isEmpty, let panel = QLPreviewPanel.shared() else {
            return
        }
        self.files = files
        panel.dataSource = self
        panel.reloadData()
        panel.currentPreviewItemIndex = min(max(index, 0), files.count - 1)
        panel.makeKeyAndOrderFront(nil)
    }

    nonisolated func numberOfPreviewItems(in _: QLPreviewPanel?) -> Int {
        MainActor.assumeIsolated { files.count }
    }

    nonisolated func previewPanel(_: QLPreviewPanel?, previewItemAt index: Int) -> (any QLPreviewItem)? {
        let file: URL? = MainActor.assumeIsolated {
            files.indices.contains(index) ? files[index] : nil
        }
        return file.map { $0 as NSURL }
    }
}

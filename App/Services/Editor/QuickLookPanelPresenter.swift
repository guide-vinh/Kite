import AppKit
import CoreKit
import Quartz

/// `QuickLookPresenting` backed by the system's `QLPreviewPanel` (G11): this object is the panel's data source while
/// it shows Kite's files. The panel is the system's one shared window; Kite only hands it local file URLs.
///
/// TREEQL (ADR 2026-12-15 tree-quick-look): the data source model, not the responder-chain one
/// (`acceptsPreviewPanelControl`). The tree is a SwiftUI `List`, which offers no responder of Kite's own to take
/// control, and this presenter lives as long as the app (built once in `AppEnvironment`), so the panel's unretained
/// `dataSource` and `delegate` never point at a freed object. A follower (the tree) gets the panel's unused keys
/// through `previewPanel(_:handle:)` and closes the panel itself when its window goes (`close(for:)`).
@MainActor
final class QuickLookPanelPresenter: NSObject, QuickLookPresenting, QLPreviewPanelDataSource, QLPreviewPanelDelegate {
    private var files: [URL] = []
    /// The source the panel follows; `nil` while it shows files handed over without one (the terminal's images).
    private var follower: QuickLookFollower?
    /// Gives the keyboard back to the window the panel opened over once the panel has closed itself (Esc).
    private let keyReturn = QuickLookKeyReturn()
    private var resignObserver: (any NSObjectProtocol)?

    override init() {
        super.init()
        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard note.object is QLPreviewPanel else {
                return
            }
            MainActor.assumeIsolated {
                self?.panelResignedKey()
            }
        }
    }

    private func panelResignedKey() {
        guard QLPreviewPanel.sharedPreviewPanelExists(), let panel = QLPreviewPanel.shared() else {
            return
        }
        keyReturn.panelResignedKey(panel: panel)
    }

    func preview(_ files: [URL], at index: Int) {
        show(files, at: index, follower: nil)
    }

    func preview(_ files: [URL], at index: Int, follower: QuickLookFollower) {
        show(files, at: index, follower: follower)
    }

    func isShowing(for followerID: UUID) -> Bool {
        guard follower?.id == followerID, QLPreviewPanel.sharedPreviewPanelExists(), let panel = QLPreviewPanel.shared()
        else {
            return false
        }
        return panel.isVisible && (panel.dataSource as AnyObject?) === self
    }

    func close(for followerID: UUID) {
        guard isShowing(for: followerID), let panel = QLPreviewPanel.shared() else {
            return
        }
        follower = nil
        panel.orderOut(nil)
    }

    private func show(_ files: [URL], at index: Int, follower: QuickLookFollower?) {
        guard !files.isEmpty, let panel = QLPreviewPanel.shared() else {
            return
        }
        self.files = files
        self.follower = follower
        panel.dataSource = self
        panel.delegate = self
        panel.reloadData()
        panel.currentPreviewItemIndex = min(max(index, 0), files.count - 1)
        guard !panel.isVisible else {
            return // Following a click in the tree: the panel shows the row and the clicked window keeps the key.
        }
        keyReturn.remember(keyWindow: NSApp.keyWindow, panel: panel)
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

    /// A key the panel does not use itself goes to the follower (↑ ↓ move the tree's selection, Space closes); with no
    /// follower, or another key, the panel handles it as before.
    nonisolated func previewPanel(_: QLPreviewPanel?, handle event: NSEvent?) -> Bool {
        guard let event, event.type == .keyDown,
              let key = QuickLookKeyCode.key(keyCode: event.keyCode, modifiers: event.modifierFlags)
        else {
            return false
        }
        return MainActor.assumeIsolated {
            guard let follower else {
                return false
            }
            follower.onKey(key)
            return true
        }
    }
}

import CoreKit
import Foundation
import Observation

/// Sizes of the workspace's sidebar and bottom panel.
///
/// Values are clamped to the `Layout` min/max on load and on every update (the bottom panel has only a minimum:
/// its upper bound is the window's, applied by `WorkspaceSplitCoordinator`). Updates are kept in memory at once
/// and written to the settings store after `saveDebounce` of idle time; `saveNow()` writes immediately.
///
/// The sidebar follows the UI text size until the user has chosen a width (ADR 0036): a stored value other than
/// `Layout.sidebarDefaultWidth` is the user's width and wins at every size; a stored 260, or no value, follows the
/// scale. The scaled default is never written to the store: the sidebar key is written only after a real drag.
@MainActor
@Observable
final class WorkspaceLayoutViewModel {
    private(set) var sidebarWidth: Double
    private(set) var bottomPanelHeight: Double

    @ObservationIgnored private let store: any SettingsStore
    @ObservationIgnored private let saveDebounce: Duration
    @ObservationIgnored private var pendingSave: Task<Void, Never>?
    /// The window's UI text size (`update(scale:)`).
    @ObservationIgnored private var scale = UIScale.medium
    /// The user's width, from the store or a drag; nil while the sidebar follows the scaled default.
    @ObservationIgnored private var chosenSidebarWidth: Double?
    /// A drag has changed the sidebar since the last write: the only reason the sidebar key is written.
    @ObservationIgnored private var hasUnsavedDrag = false

    init(store: any SettingsStore, saveDebounce: Duration) {
        self.store = store
        self.saveDebounce = saveDebounce
        let stored = store.value(for: AppSettings.sidebarWidth)
        chosenSidebarWidth = stored == Layout.sidebarDefaultWidth ? nil : stored
        sidebarWidth = min(max(stored, Layout.sidebarMinWidth), Layout.sidebarMaxWidth)
        bottomPanelHeight = Self.clampedBottomPanelHeight(store.value(for: AppSettings.bottomPanelHeight))
    }

    /// The narrowest the sidebar may be at the current text size.
    var sidebarMinimumWidth: Double {
        Layout.sidebarMinimumWidth(at: scale)
    }

    /// Sets the UI text size. Returns whether the sidebar's width changed (the caller then re-applies the divider):
    /// a following sidebar moves, a user's width stays, shown clamped to the new minimum.
    @discardableResult
    func update(scale newScale: UIScale) -> Bool {
        guard newScale != scale else {
            return false
        }
        scale = newScale
        let width = chosenSidebarWidth.map(clampedSidebarWidth) ?? Layout.sidebarDefaultWidth(at: scale)
        guard width != sidebarWidth else {
            return false
        }
        sidebarWidth = width
        return true
    }

    /// Called when the user drags the sidebar divider. A drag to exactly `Layout.sidebarDefaultWidth` returns the
    /// sidebar to following the scale (ADR 0036).
    func updateSidebarWidth(_ width: Double) {
        let clamped = clampedSidebarWidth(width)
        sidebarWidth = clamped
        chosenSidebarWidth = clamped == Layout.sidebarDefaultWidth ? nil : clamped
        hasUnsavedDrag = true
        scheduleSave()
    }

    /// Called with the sidebar column's laid-out width. Only real divider moves are stored: widths within
    /// `paneSizeChangeThreshold` of the current one are pixel rounding, and widths outside the allowed range come
    /// from transient layout passes (column appearing or animating), never from a drag.
    func sidebarDidResize(to width: Double) {
        guard (sidebarMinimumWidth ... Layout.sidebarMaxWidth).contains(width),
              abs(width - sidebarWidth) >= Layout.paneSizeChangeThreshold
        else {
            return
        }
        updateSidebarWidth(width)
    }

    /// Called when the user drags the bottom panel divider.
    func updateBottomPanelHeight(_ height: Double) {
        bottomPanelHeight = Self.clampedBottomPanelHeight(height)
        scheduleSave()
    }

    /// Waits until the pending debounced save (if any) has finished.
    func flushPendingSave() async {
        await pendingSave?.value
    }

    /// Cancels the pending debounced save and writes the current sizes immediately.
    func saveNow() {
        pendingSave?.cancel()
        pendingSave = nil
        persist()
    }

    private func scheduleSave() {
        pendingSave?.cancel()
        let debounce = saveDebounce
        pendingSave = Task { [weak self] in
            do {
                try await Task.sleep(for: debounce)
            } catch {
                // Cancelled: a newer update rescheduled the save, or `saveNow()` already wrote it.
                return
            }
            self?.persist()
        }
    }

    private func persist() {
        if hasUnsavedDrag {
            // The chosen width, or 260 when a drag came back to the default: never a scaled default.
            store.set(chosenSidebarWidth ?? Layout.sidebarDefaultWidth, for: AppSettings.sidebarWidth)
            hasUnsavedDrag = false
        }
        store.set(bottomPanelHeight, for: AppSettings.bottomPanelHeight)
    }

    private func clampedSidebarWidth(_ width: Double) -> Double {
        min(max(width, sidebarMinimumWidth), Layout.sidebarMaxWidth)
    }

    /// At least `Layout.bottomPanelMinHeight`; no fixed maximum (the split view keeps the main area's minimum in the
    /// current window, without rewriting the stored height). A non-finite value is not a height: the default.
    private static func clampedBottomPanelHeight(_ height: Double) -> Double {
        guard height.isFinite else {
            return Layout.bottomPanelDefaultHeight
        }
        return max(height, Layout.bottomPanelMinHeight)
    }
}

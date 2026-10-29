import CoreKit
import Foundation
import Observation

/// Sizes of the workspace's sidebar and bottom panel.
///
/// Values are clamped to the `Layout` min/max on load and on every update. Updates are kept in memory at once
/// and written to the settings store after `saveDebounce` of idle time; `saveNow()` writes immediately.
@MainActor
@Observable
final class WorkspaceLayoutViewModel {
    private(set) var sidebarWidth: Double
    private(set) var bottomPanelHeight: Double

    @ObservationIgnored private let store: any SettingsStore
    @ObservationIgnored private let saveDebounce: Duration
    @ObservationIgnored private var pendingSave: Task<Void, Never>?

    init(store: any SettingsStore, saveDebounce: Duration) {
        self.store = store
        self.saveDebounce = saveDebounce
        sidebarWidth = Self.clampedSidebarWidth(store.value(for: AppSettings.sidebarWidth))
        bottomPanelHeight = Self.clampedBottomPanelHeight(store.value(for: AppSettings.bottomPanelHeight))
    }

    /// Called when the user drags the sidebar divider.
    func updateSidebarWidth(_ width: Double) {
        sidebarWidth = Self.clampedSidebarWidth(width)
        scheduleSave()
    }

    /// Called with the sidebar column's laid-out width. Only real divider moves are stored: widths within
    /// `paneSizeChangeThreshold` of the current one are pixel rounding, and widths outside the allowed range come
    /// from transient layout passes (column appearing or animating), never from a drag.
    func sidebarDidResize(to width: Double) {
        guard (Layout.sidebarMinWidth ... Layout.sidebarMaxWidth).contains(width),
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
        store.set(sidebarWidth, for: AppSettings.sidebarWidth)
        store.set(bottomPanelHeight, for: AppSettings.bottomPanelHeight)
    }

    private static func clampedSidebarWidth(_ width: Double) -> Double {
        min(max(width, Layout.sidebarMinWidth), Layout.sidebarMaxWidth)
    }

    private static func clampedBottomPanelHeight(_ height: Double) -> Double {
        min(max(height, Layout.bottomPanelMinHeight), Layout.bottomPanelMaxHeight)
    }
}

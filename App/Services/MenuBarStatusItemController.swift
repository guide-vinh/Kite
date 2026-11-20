import Foundation
import Observation
import SwiftUI

/// The menu bar's AI sessions icon and panel (step 51), over `MenuBarStatusItemHosting`. One instance app-wide, owned
/// by the composition root; `start()` begins following the view model.
///
/// - The status item is in the menu bar only while `viewModel.isShown` (Settings → General); turning it off removes
///   it at once. Its template image follows `viewModel.iconState`, its VoiceOver label the counts
///   (`MenuBarSessionText.iconLabel`). Both are followed with `withObservationTracking`, so no timer runs.
/// - A click on the item opens or closes the panel. Opening refreshes the view model's clock and starts the
///   `Timing.menuBarSessionsRefresh` tick, which stops when the panel closes, however it closes.
/// - Each action of the panel (`actions`) closes it first, then acts: a row brings Kite forward on its project and tab.
///
/// Quitting Kite takes the item with the process: it is not a login item or a helper.
@MainActor
final class MenuBarStatusItemController {
    let viewModel: MenuBarSessionsViewModel
    private let host: any MenuBarStatusItemHosting
    private let appName: String
    private let makeContent: @MainActor (MenuBarSessionsActions) -> AnyView
    private var isStarted = false
    private var tick: Task<Void, Never>?

    /// - Parameter makeContent: the panel's view for the given actions (themed by the composition root).
    init(
        viewModel: MenuBarSessionsViewModel,
        host: any MenuBarStatusItemHosting,
        appName: String,
        makeContent: @escaping @MainActor (MenuBarSessionsActions) -> AnyView
    ) {
        self.viewModel = viewModel
        self.host = host
        self.appName = appName
        self.makeContent = makeContent
    }

    /// The status item is in the menu bar (never under tests: the host is inert there).
    var isItemInstalled: Bool {
        host.isItemInstalled
    }

    /// The panel's actions: each closes the panel, then acts.
    var actions: MenuBarSessionsActions {
        MenuBarSessionsActions(
            open: { [weak self] row in
                self?.closePanel()
                self?.viewModel.open(row)
            },
            newSession: { [weak self] in
                self?.closePanel()
                self?.viewModel.newAISession()
            },
            openApp: { [weak self] in
                self?.closePanel()
                self?.viewModel.openKite()
            }
        )
    }

    /// Starts following the view model (once; later calls do nothing).
    func start() {
        guard !isStarted else {
            return
        }
        isStarted = true
        follow()
    }

    /// A click on the status item.
    func togglePanel() {
        if host.isPanelShown {
            closePanel()
        } else {
            openPanel()
        }
    }

    func openPanel() {
        guard host.isItemInstalled, !host.isPanelShown else {
            return
        }
        viewModel.refresh()
        host.showPanel(makeContent(actions)) { [weak self] in
            self?.stopTick()
        }
        startTick()
    }

    func closePanel() {
        host.closePanel()
        stopTick()
    }

    // MARK: Private

    /// Applies the view model to the host, and again after each change of what that read (one main-actor turn later:
    /// observation fires before the change).
    private func follow() {
        withObservationTracking {
            apply()
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.follow()
            }
        }
    }

    private func apply() {
        guard viewModel.isShown else {
            stopTick()
            host.removeItem()
            return
        }
        let snapshot = viewModel.snapshot
        host.installItem { [weak self] in
            self?.togglePanel()
        }
        host.showIcon(
            ImageAssetName(menuBar: snapshot.iconState),
            accessibilityLabel: MenuBarSessionText.iconLabel(snapshot, appName: appName)
        )
        if host.isPanelShown {
            host.panelContentDidChange()
        }
    }

    /// Moves the rows' clock every `Timing.menuBarSessionsRefresh` while the panel is open.
    private func startTick() {
        stopTick()
        tick = Task { @MainActor [weak self] in
            while true {
                do {
                    try await Task.sleep(for: Timing.menuBarSessionsRefresh)
                } catch {
                    return // Cancelled: the panel closed.
                }
                guard let self else {
                    return
                }
                viewModel.refresh()
            }
        }
    }

    private func stopTick() {
        tick?.cancel()
        tick = nil
    }
}

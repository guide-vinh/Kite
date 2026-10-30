import AppKit
import CoreKit
import Foundation
import Observation
import os

/// The terminal panel of one workspace: its tabs, the selected tab and keyboard focus.
///
/// Waits for the app's login-shell environment (`ShellEnvironmentLoader`), then opens the first tab once.
/// Every session runs the login shell in the project root with that environment. Sessions belong to their tab;
/// switching tabs never recreates a session or its view.
@MainActor
@Observable
final class TerminalTabsViewModel {
    /// Tabs in display order.
    private(set) var tabs: [TerminalTab] = []
    private(set) var selectedTabID: UUID?
    /// The tab whose terminal view (or a descendant) is the window's first responder.
    private(set) var focusedTabID: UUID?
    private(set) var isFallbackNoticeDismissed = false

    @ObservationIgnored private let loader: ShellEnvironmentLoader
    @ObservationIgnored private let sessionProvider: any TerminalSessionProvider
    @ObservationIgnored private let configurationFactory: TerminalConfigurationFactory
    @ObservationIgnored private let logger: Logger
    @ObservationIgnored private var didOpenFirstTab = false
    @ObservationIgnored private var isClosed = false
    /// The colors for the current appearance, set by the panel; new sessions start with them.
    @ObservationIgnored private(set) var theme: TerminalTheme?

    init(
        loader: ShellEnvironmentLoader,
        sessionProvider: any TerminalSessionProvider,
        settings: any SettingsStore,
        projectRoot: URL,
        logger: Logger
    ) {
        self.loader = loader
        self.sessionProvider = sessionProvider
        configurationFactory = TerminalConfigurationFactory(settings: settings, projectRoot: projectRoot)
        self.logger = logger
    }

    /// The resolved environment, or `nil` while it is still loading.
    var environment: ShellEnvironment? {
        guard case let .ready(environment) = loader.state else {
            return nil
        }
        return environment
    }

    var isLoading: Bool {
        environment == nil
    }

    /// New tabs can be opened once the environment is ready and the workspace is open.
    var canCreateTab: Bool {
        environment != nil && !isClosed
    }

    var selectedTab: TerminalTab? {
        tabs.first { $0.id == selectedTabID }
    }

    /// `true` while keyboard focus is inside one of this panel's terminal views.
    var isTerminalFocused: Bool {
        guard let focusedTabID else {
            return false
        }
        return tabs.contains { $0.id == focusedTabID }
    }

    /// Shown when the environment is the app's own one because the login shell could not be captured.
    var showsFallbackNotice: Bool {
        guard case .fallback = environment?.source else {
            return false
        }
        return !isFallbackNoticeDismissed
    }

    /// Waits until the environment is ready, then opens the first tab (only on the first call that gets there).
    /// Called from the panel's `.task`; returns early when that task is cancelled.
    func activate() async {
        guard await waitForEnvironment() != nil, !didOpenFirstTab, !isClosed else {
            return
        }
        didOpenFirstTab = true
        newTab()
    }

    /// ⌘T: opens a tab at the end, selects it and starts its shell in `workingDirectory` (default: the project root;
    /// Open Terminal Here passes a folder).
    func newTab(workingDirectory: URL? = nil) {
        guard let environment, !isClosed else {
            return
        }
        let tab = TerminalTab(workingDirectory: workingDirectory)
        tabs.append(tab)
        selectedTabID = tab.id
        launch(in: tab, environment: environment)
    }

    func select(id: UUID) {
        guard tabs.contains(where: { $0.id == id }) else {
            return
        }
        selectedTabID = id
    }

    /// Ends the tab's shell and removes it; a selected tab passes the selection to its neighbour.
    func closeTab(id: UUID) {
        guard let index = tabs.firstIndex(where: { $0.id == id }) else {
            return
        }
        tabs[index].session?.terminate()
        tabs.remove(at: index)
        if focusedTabID == id {
            focusedTabID = nil
        }
        if selectedTabID == id {
            selectedTabID = tabs.isEmpty ? nil : tabs[min(index, tabs.count - 1)].id
        }
    }

    /// ⌘W while the terminal has focus.
    func closeSelectedTab() {
        guard let selectedTabID else {
            return
        }
        closeTab(id: selectedTabID)
    }

    /// Starts a new session with the same configuration in the same tab (same id and position).
    func restart(id: UUID) {
        guard let environment, !isClosed, let tab = tabs.first(where: { $0.id == id }) else {
            return
        }
        tab.session?.terminate()
        launch(in: tab, environment: environment)
    }

    /// Sets the terminal colors (on first appearance and whenever light/dark changes) for every open session and the
    /// sessions opened later.
    func apply(theme: TerminalTheme) {
        guard theme != self.theme else {
            return
        }
        self.theme = theme
        for tab in tabs {
            tab.session?.apply(theme: theme)
        }
    }

    func dismissFallbackNotice() {
        isFallbackNoticeDismissed = true
    }

    /// Reported by the tab's host view whenever the window's first responder changes.
    func updateFocus(tabID: UUID, isFocused: Bool) {
        if isFocused {
            focusedTabID = tabID
        } else if focusedTabID == tabID {
            focusedTabID = nil
        }
    }

    /// The workspace is going away: ends every shell and removes all tabs. No tab opens afterwards.
    func terminateAll() {
        isClosed = true
        for tab in tabs {
            tab.session?.terminate()
        }
        tabs = []
        selectedTabID = nil
        focusedTabID = nil
    }

    // MARK: Private

    private func launch(in tab: TerminalTab, environment: ShellEnvironment) {
        guard environment.shell != nil else {
            logger.error("No usable login shell; the terminal tab shows an error")
            tab.fail(with: .start(.noUsableShell))
            return
        }
        let session = sessionProvider.makeSession(configuration: configurationFactory.configuration(
            for: environment,
            theme: theme,
            workingDirectory: tab.workingDirectory
        ))
        guard let view = session.view as? NSView else {
            logger.error("Terminal session view is not an NSView; not starting it")
            tab.fail(with: .unsupportedView)
            return
        }
        let sessionID = session.id
        session.onExit = { [weak tab] status in
            tab?.sessionDidExit(sessionID: sessionID, status: status)
        }
        tab.attach(session: session, view: view)
        do {
            try session.start()
        } catch {
            logger.error("Terminal session failed to start: \(error.localizedDescription, privacy: .private)")
            tab.fail(with: .start(error))
        }
    }

    /// Returns the environment once the loader is ready, or `nil` if the calling task was cancelled first.
    private func waitForEnvironment() async -> ShellEnvironment? {
        while !Task.isCancelled {
            if let environment {
                return environment
            }
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                withObservationTracking {
                    _ = loader.state
                } onChange: {
                    continuation.resume()
                }
            }
        }
        return nil
    }
}

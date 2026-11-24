import AppKit
import CoreKit
import Foundation
import Observation

/// The one owner of macOS Secure Event Input for the terminal (FR-TERM-88, KX-SKE), app-wide.
///
/// Each project's terminal panel requests it for its focused tab while that tab's pty is at a password prompt
/// (`TerminalTabsViewModel+SecureInput`) and withdraws the request when the prompt ends, focus leaves or the tab
/// closes. Secure input is on while Settings → Shell → "Secure input at password prompts" is on, Kite is the active
/// app and a requesting tab's terminal is in the key window; it goes off as soon as any of these stops. The system call
/// is counted and process-wide, so only this object calls it, and only on a change: exactly one `enable()` per
/// `disable()`.
@MainActor
@Observable
final class TerminalSecureInputCoordinator {
    /// The tab whose password prompt has secure input on now; `nil` while it is off. Its pill shows the lock.
    private(set) var securedTabID: UUID?
    /// Whether Kite is the active app; followed from AppKit once `startObserving()` ran.
    @ObservationIgnored private(set) var isAppActive: Bool
    /// Whether this object has secure input on (it called `enable()` and not yet `disable()`).
    @ObservationIgnored private(set) var isHeld = false

    @ObservationIgnored private let controller: any SecureEventInputControlling
    @ObservationIgnored private let store: any SettingsStore
    /// Each requesting tab, with whether its terminal is in the key window now (asked at each update).
    @ObservationIgnored private var requests: [UUID: @MainActor () -> Bool] = [:]
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    init(controller: any SecureEventInputControlling, store: any SettingsStore, isAppActive: Bool = true) {
        self.controller = controller
        self.store = store
        self.isAppActive = isAppActive
    }

    /// Settings → Shell → "Secure input at password prompts".
    var isEnabled: Bool {
        store.value(for: AppSettings.terminalSecureInputAtPasswordPrompts)
    }

    /// Tab `id`'s terminal has the keyboard focus and is at a password prompt; `isInKeyWindow` says whether its view
    /// is in the key window now. A second request for the same tab replaces the first.
    func request(tab id: UUID, isInKeyWindow: @escaping @MainActor () -> Bool) {
        requests[id] = isInKeyWindow
        update()
    }

    /// Tab `id` no longer asks for secure input (its prompt ended, focus left, the tab or the panel closed).
    func withdraw(tab id: UUID) {
        guard requests.removeValue(forKey: id) != nil else {
            return
        }
        update()
    }

    /// Kite became active or inactive.
    func setAppActive(_ active: Bool) {
        isAppActive = active
        update()
    }

    /// Turns secure input on or off to match the setting, the app's activation, the requests and the key window.
    func update() {
        let target = isEnabled && isAppActive ? requests.first { $0.value() }?.key : nil
        if target != nil, !isHeld {
            controller.enable()
            isHeld = true
        } else if target == nil, isHeld {
            controller.disable()
            isHeld = false
        }
        if securedTabID != target {
            securedTabID = target
        }
    }

    /// Follows Kite's activation and every window's key changes from AppKit (called once a window appears; never in
    /// tests). A key change is applied after AppKit finished it, so the new key window answers.
    func startObserving() {
        guard observers.isEmpty else {
            return
        }
        let center = NotificationCenter.default
        for (name, active) in [
            (NSApplication.didBecomeActiveNotification, true), (NSApplication.didResignActiveNotification, false),
        ] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.setAppActive(active) }
            })
        }
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in self?.update() }
            })
        }
        setAppActive(NSApp.isActive)
    }
}

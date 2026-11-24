import AppKit
import CoreKit
import Foundation
import Observation

/// The one owner of macOS Secure Event Input for an app's terminals (FR-TERM-88, KX-SKE), app-wide.
///
/// Each terminal panel requests it for its focused terminal while that terminal's pty is at a password prompt (Kite:
/// `TerminalTabsViewModel+SecureInput`) and withdraws the request when the prompt ends, focus leaves or the terminal
/// closes. Secure input is on while the requesting terminal's host allows it
/// (`TerminalEmbedHost.securesPasswordPrompts`), the app is active and that terminal is in the key window; it goes off
/// as soon as any of these stops. The system call is counted and process-wide, so only this object calls it, and only
/// on a change: exactly one `enable()` per `disable()`.
@MainActor
@Observable
public final class TerminalSecureInputCoordinator {
    /// The terminal whose password prompt has secure input on now; `nil` while it is off. Kite's pill shows the lock.
    public private(set) var securedTabID: UUID?
    /// Whether the app is active; followed from AppKit once `startObserving()` ran.
    @ObservationIgnored public private(set) var isAppActive: Bool
    /// Whether this object has secure input on (it called `enable()` and not yet `disable()`).
    @ObservationIgnored public private(set) var isHeld = false

    /// One terminal's request: whether its host allows secure input now, and whether its view is in the key window.
    private struct Request {
        let isAllowed: @MainActor () -> Bool
        let isInKeyWindow: @MainActor () -> Bool
    }

    @ObservationIgnored private let controller: any SecureEventInputControlling
    /// Each requesting terminal, asked at each update.
    @ObservationIgnored private var requests: [UUID: Request] = [:]
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    /// A coordinator over `controller` (the system's secure input, or an inert one under tests).
    public init(controller: any SecureEventInputControlling, isAppActive: Bool = true) {
        self.controller = controller
        self.isAppActive = isAppActive
    }

    /// Terminal `id` has the keyboard focus and is at a password prompt; `policy` is its host, whose
    /// `securesPasswordPrompts` is read at each update (held weakly: a released host allows nothing), and
    /// `isInKeyWindow` says whether its view is in the key window now. A second request for the same terminal replaces
    /// the first.
    public func request(
        tab id: UUID, policy: any TerminalEmbedHost, isInKeyWindow: @escaping @MainActor () -> Bool
    ) {
        requests[id] = Request(
            isAllowed: { [weak policy] in policy?.securesPasswordPrompts == true },
            isInKeyWindow: isInKeyWindow
        )
        update()
    }

    /// Terminal `id` no longer asks for secure input (its prompt ended, focus left, the terminal or the panel closed).
    public func withdraw(tab id: UUID) {
        guard requests.removeValue(forKey: id) != nil else {
            return
        }
        update()
    }

    /// The app became active or inactive.
    public func setAppActive(_ active: Bool) {
        isAppActive = active
        update()
    }

    /// Turns secure input on or off to match the hosts' policy, the app's activation, the requests and the key window.
    /// Call it after the policy changed (Kite: the Settings switch).
    public func update() {
        let target = isAppActive ? requests.first { $0.value.isAllowed() && $0.value.isInKeyWindow() }?.key : nil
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

    /// Follows the app's activation and every window's key changes from AppKit (called once a window appears; never in
    /// tests). A key change is applied after AppKit finished it, so the new key window answers.
    public func startObserving() {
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

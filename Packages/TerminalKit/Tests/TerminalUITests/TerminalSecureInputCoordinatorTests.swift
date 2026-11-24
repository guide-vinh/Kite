import CoreKit
import Foundation
import TerminalUI
import Testing

/// FR-TERM-88: the one owner of Secure Event Input keeps the counted system calls balanced over every transition
/// (request, withdraw, key window, app activation, the host's policy) and never turns it on while the policy is off.
/// Kite's own Settings switch is covered by `AppTests/KiteSecureInputPolicyTests`.
@MainActor
struct TerminalSecureInputCoordinatorTests {
    /// Whether a requesting tab's window is key, changed by the test.
    @MainActor
    private final class KeyWindowFlag {
        var value = true
    }

    private let controller = SurfaceFakeSecureEventInput()
    /// The requests' policy; it allows secure input unless a test turns it off.
    private let host = SurfaceFakeHost()
    private let tab = UUID()
    private let otherTab = UUID()

    init() {
        host.securesPasswordPrompts = true
    }

    private func makeCoordinator() -> TerminalSecureInputCoordinator {
        TerminalSecureInputCoordinator(controller: controller)
    }

    /// The calls stayed within one `enable()` at a time and ended with as many `disable()`s.
    private func expectBalancedAndOff() {
        #expect(controller.lowest == 0 && controller.highest <= 1, "\(controller.calls)")
        #expect(controller.count == 0, "\(controller.calls)")
    }

    @Test func aRequestInTheKeyWindowTurnsItOnAndItsWithdrawTurnsItOff() {
        let coordinator = makeCoordinator()
        coordinator.request(tab: tab, policy: host) { true }
        #expect(controller.calls == [.enable])
        #expect(coordinator.securedTabID == tab)
        coordinator.request(tab: tab, policy: host) { true } // The same tab again: nothing more.
        #expect(controller.calls == [.enable])
        coordinator.withdraw(tab: tab)
        coordinator.withdraw(tab: tab) // A second withdraw: nothing more.
        #expect(controller.calls == [.enable, .disable])
        #expect(coordinator.securedTabID == nil)
        expectBalancedAndOff()
    }

    @Test func focusLeavingTheKeyWindowAndComingBackStaysBalanced() {
        let coordinator = makeCoordinator()
        let isKey = KeyWindowFlag()
        coordinator.request(tab: tab, policy: host) { isKey.value }
        for _ in 0 ..< 3 {
            isKey.value = false
            coordinator.update() // The window resigned key.
            #expect(!controller.isEnabled && coordinator.securedTabID == nil)
            isKey.value = true
            coordinator.update() // The window became key again.
            #expect(controller.isEnabled && coordinator.securedTabID == tab)
        }
        coordinator.withdraw(tab: tab)
        #expect(controller.calls.count == 8)
        expectBalancedAndOff()
    }

    @Test func aRequestOutsideTheKeyWindowDoesNothing() {
        let coordinator = makeCoordinator()
        coordinator.request(tab: tab, policy: host) { false }
        #expect(controller.calls.isEmpty)
        #expect(coordinator.securedTabID == nil)
    }

    @Test func appDeactivationTurnsItOffAndActivationBackOn() {
        let coordinator = makeCoordinator()
        coordinator.request(tab: tab, policy: host) { true }
        coordinator.setAppActive(false)
        #expect(!controller.isEnabled && coordinator.securedTabID == nil)
        coordinator.setAppActive(false)
        coordinator.setAppActive(true)
        #expect(controller.isEnabled && coordinator.securedTabID == tab)
        coordinator.withdraw(tab: tab)
        #expect(controller.calls == [.enable, .disable, .enable, .disable])
        expectBalancedAndOff()
    }

    @Test func twoTabsShareOneEnable() {
        let coordinator = makeCoordinator()
        let firstIsKey = KeyWindowFlag()
        coordinator.request(tab: tab, policy: host) { firstIsKey.value }
        coordinator.request(tab: otherTab, policy: host) { !firstIsKey.value }
        firstIsKey.value = false
        coordinator.update() // The other window became key: still on, for the other tab.
        #expect(coordinator.securedTabID == otherTab)
        coordinator.withdraw(tab: otherTab)
        coordinator.withdraw(tab: tab)
        #expect(controller.calls == [.enable, .disable])
        expectBalancedAndOff()
    }

    @Test func withThePolicyOffItIsNeverTurnedOn() {
        host.securesPasswordPrompts = false
        let coordinator = makeCoordinator()
        coordinator.request(tab: tab, policy: host) { true }
        coordinator.setAppActive(true)
        coordinator.update()
        #expect(controller.calls.isEmpty)
        #expect(coordinator.securedTabID == nil)
    }

    @Test func turningThePolicyOffWhileOnTurnsItOff() {
        let coordinator = makeCoordinator()
        coordinator.request(tab: tab, policy: host) { true }
        host.securesPasswordPrompts = false
        coordinator.update()
        #expect(controller.calls == [.enable, .disable])
        #expect(coordinator.securedTabID == nil)
        expectBalancedAndOff()
    }

    @Test func aReleasedPolicyAllowsNothing() {
        let coordinator = makeCoordinator()
        var released: SurfaceFakeHost? = SurfaceFakeHost()
        released?.securesPasswordPrompts = true
        if let released {
            coordinator.request(tab: tab, policy: released) { true }
        }
        #expect(controller.isEnabled)
        released = nil
        coordinator.update()
        #expect(controller.calls == [.enable, .disable])
        #expect(coordinator.securedTabID == nil)
        expectBalancedAndOff()
    }
}

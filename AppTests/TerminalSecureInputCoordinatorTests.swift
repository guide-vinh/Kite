import CoreKit
import Foundation
@testable import Kite
import Testing

/// FR-TERM-88: the one owner of Secure Event Input keeps the counted system calls balanced over every transition
/// (request, withdraw, key window, app activation, setting) and never turns it on while the setting is off.
@MainActor
struct TerminalSecureInputCoordinatorTests {
    /// Whether a requesting tab's window is key, changed by the test.
    @MainActor
    private final class KeyWindowFlag {
        var value = true
    }

    private let controller = FakeSecureEventInput()
    private let settings = FakeSettingsStore()
    private let tab = UUID()
    private let otherTab = UUID()

    private func makeCoordinator() -> TerminalSecureInputCoordinator {
        TerminalSecureInputCoordinator(controller: controller, store: settings)
    }

    /// The calls stayed within one `enable()` at a time and ended with as many `disable()`s.
    private func expectBalancedAndOff() {
        #expect(controller.lowest == 0 && controller.highest <= 1, "\(controller.calls)")
        #expect(controller.count == 0, "\(controller.calls)")
    }

    @Test func theSettingIsOnByDefault() {
        #expect(AppSettings.terminalSecureInputAtPasswordPrompts.defaultValue)
        #expect(makeCoordinator().isEnabled)
    }

    @Test func aRequestInTheKeyWindowTurnsItOnAndItsWithdrawTurnsItOff() {
        let coordinator = makeCoordinator()
        coordinator.request(tab: tab) { true }
        #expect(controller.calls == [.enable])
        #expect(coordinator.securedTabID == tab)
        coordinator.request(tab: tab) { true } // The same tab again: nothing more.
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
        coordinator.request(tab: tab) { isKey.value }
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
        coordinator.request(tab: tab) { false }
        #expect(controller.calls.isEmpty)
        #expect(coordinator.securedTabID == nil)
    }

    @Test func appDeactivationTurnsItOffAndActivationBackOn() {
        let coordinator = makeCoordinator()
        coordinator.request(tab: tab) { true }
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
        coordinator.request(tab: tab) { firstIsKey.value }
        coordinator.request(tab: otherTab) { !firstIsKey.value }
        firstIsKey.value = false
        coordinator.update() // The other window became key: still on, for the other tab.
        #expect(coordinator.securedTabID == otherTab)
        coordinator.withdraw(tab: otherTab)
        coordinator.withdraw(tab: tab)
        #expect(controller.calls == [.enable, .disable])
        expectBalancedAndOff()
    }

    @Test func withTheSettingOffItIsNeverTurnedOn() {
        settings.set(false, for: AppSettings.terminalSecureInputAtPasswordPrompts)
        let coordinator = makeCoordinator()
        coordinator.request(tab: tab) { true }
        coordinator.setAppActive(true)
        coordinator.update()
        #expect(controller.calls.isEmpty)
        #expect(coordinator.securedTabID == nil)
    }

    @Test func turningTheSettingOffWhileOnTurnsItOff() {
        let coordinator = makeCoordinator()
        coordinator.request(tab: tab) { true }
        settings.set(false, for: AppSettings.terminalSecureInputAtPasswordPrompts)
        coordinator.update()
        #expect(controller.calls == [.enable, .disable])
        #expect(coordinator.securedTabID == nil)
        expectBalancedAndOff()
    }

    @Test func theSettingsSwitchAppliesAtOnce() {
        let coordinator = makeCoordinator()
        let behavior = TerminalBehaviorSettingsViewModel(store: settings)
        behavior.onSecureInputChange = { coordinator.update() }
        #expect(behavior.secureInputAtPasswordPrompts)
        coordinator.request(tab: tab) { true }
        behavior.secureInputAtPasswordPrompts = false
        #expect(!settings.value(for: AppSettings.terminalSecureInputAtPasswordPrompts))
        #expect(!controller.isEnabled)
        behavior.secureInputAtPasswordPrompts = true
        #expect(controller.isEnabled)
        coordinator.withdraw(tab: tab)
        expectBalancedAndOff()
    }
}

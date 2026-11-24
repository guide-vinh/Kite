import CoreKit
import Foundation
@testable import Kite
import TerminalUI
import Testing

/// FR-TERM-88 in Kite: the panel's `KiteTerminalHost` gives Settings → Shell → "Secure input at password prompts" as
/// the policy of `TerminalSecureInputCoordinator` (TerminalUI), on by default, and the Settings switch applies at
/// once. The coordinator's own transitions are tested in `TerminalUITests/TerminalSecureInputCoordinatorTests`.
@MainActor
struct KiteSecureInputPolicyTests {
    private let fixture = TerminalTestFixture()
    private let controller = FakeSecureEventInput()
    private let tab = UUID()

    @Test func theSettingIsOnByDefault() {
        #expect(AppSettings.terminalSecureInputAtPasswordPrompts.defaultValue)
        #expect(fixture.makeViewModel().host.securesPasswordPrompts)
    }

    @Test func theSettingsSwitchAppliesAtOnce() {
        let host = fixture.makeViewModel().host
        let coordinator = TerminalSecureInputCoordinator(controller: controller)
        let behavior = TerminalBehaviorSettingsViewModel(store: fixture.settings)
        behavior.onSecureInputChange = { coordinator.update() }
        #expect(behavior.secureInputAtPasswordPrompts)
        coordinator.request(tab: tab, policy: host) { true }
        behavior.secureInputAtPasswordPrompts = false
        #expect(!fixture.settings.value(for: AppSettings.terminalSecureInputAtPasswordPrompts))
        #expect(!host.securesPasswordPrompts)
        #expect(!controller.isEnabled)
        behavior.secureInputAtPasswordPrompts = true
        #expect(controller.isEnabled)
        coordinator.withdraw(tab: tab)
        #expect(controller.lowest == 0 && controller.highest <= 1, "\(controller.calls)")
        #expect(controller.count == 0, "\(controller.calls)")
    }
}

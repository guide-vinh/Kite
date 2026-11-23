import CoreKit
import Foundation
@testable import Kite
import Testing

/// FR-TERM-88: a terminal panel requests secure input for its focused tab while that tab is at a password prompt, and
/// withdraws it when the prompt ends, focus leaves, the tab closes or its shell ends; the pill's lock follows. The
/// pty is read only for the focused tab, after a change, and never while the setting is off.
@MainActor
struct TerminalSecureInputTabsTests {
    private let fixture = TerminalTestFixture()
    private let controller = FakeSecureEventInput()

    private struct Panel {
        let viewModel: TerminalTabsViewModel
        let coordinator: TerminalSecureInputCoordinator
        let tab: TerminalTab
        let session: FakeTerminalSession
    }

    /// An activated panel connected to a coordinator over the fake; every view counts as in the key window.
    private func makePanel() async throws -> Panel {
        let viewModel = await fixture.makeActivatedViewModel()
        let coordinator = TerminalSecureInputCoordinator(controller: controller, store: fixture.settings)
        viewModel.connectSecureInput(coordinator)
        viewModel.secretPromptWatch.isInKeyWindow = { _ in true }
        let tab = try #require(viewModel.tabs.first)
        let session = try #require(fixture.session(of: tab))
        return Panel(viewModel: viewModel, coordinator: coordinator, tab: tab, session: session)
    }

    /// The panel's pending check, done.
    private func settle(_ panel: Panel) async {
        await panel.viewModel.secretPromptWatch.check?.value
    }

    private func isOn(_ panel: Panel) -> Bool {
        controller.isEnabled && panel.viewModel.showsSecureInput(tabID: panel.tab.id)
    }

    private func expectBalancedAndOff(_ panel: Panel) {
        #expect(controller.lowest == 0 && controller.highest <= 1, "\(controller.calls)")
        #expect(controller.count == 0, "\(controller.calls)")
        #expect(!panel.viewModel.showsSecureInput(tabID: panel.tab.id))
    }

    @Test func focusAtAPromptTurnsItOnAndLosingFocusTurnsItOff() async throws {
        let panel = try await makePanel()
        panel.session.isAtSecretPromptResult = true
        panel.viewModel.updateFocus(tabID: panel.tab.id, isFocused: true)
        #expect(isOn(panel))
        panel.viewModel.updateFocus(tabID: panel.tab.id, isFocused: false)
        #expect(!controller.isEnabled)
        panel.viewModel.updateFocus(tabID: panel.tab.id, isFocused: true)
        #expect(isOn(panel))
        panel.viewModel.updateFocus(tabID: panel.tab.id, isFocused: false)
        #expect(controller.calls == [.enable, .disable, .enable, .disable])
        expectBalancedAndOff(panel)
    }

    @Test func outputThatStartsAPromptTurnsItOnAndTypingThatEndsItTurnsItOff() async throws {
        let panel = try await makePanel()
        panel.viewModel.updateFocus(tabID: panel.tab.id, isFocused: true)
        #expect(!controller.isEnabled, "the shell's own prompt is not a password prompt")
        panel.session.isAtSecretPromptResult = true // ssh turned echo off, then printed its prompt.
        panel.session.simulateAgentSignal(.output)
        await settle(panel)
        #expect(isOn(panel))
        panel.session.isAtSecretPromptResult = false // Return: the program read the line and turned echo back on.
        panel.session.simulateUserInput()
        await settle(panel)
        expectBalancedAndOff(panel)
    }

    @Test func whileAtAPromptItIsPolledSoAPromptEndingWithoutOutputTurnsItOff() async throws {
        let panel = try await makePanel()
        panel.session.isAtSecretPromptResult = true
        panel.viewModel.updateFocus(tabID: panel.tab.id, isFocused: true)
        #expect(isOn(panel))
        panel.session.isAtSecretPromptResult = false // A timeout: echo is back on and nothing was printed.
        await settle(panel)
        expectBalancedAndOff(panel)
    }

    @Test func closingTheTabTurnsItOff() async throws {
        let panel = try await makePanel()
        panel.session.isAtSecretPromptResult = true
        panel.viewModel.updateFocus(tabID: panel.tab.id, isFocused: true)
        #expect(isOn(panel))
        panel.viewModel.closeTab(id: panel.tab.id)
        expectBalancedAndOff(panel)
    }

    @Test func closingThePanelTurnsItOff() async throws {
        let panel = try await makePanel()
        panel.session.isAtSecretPromptResult = true
        panel.viewModel.updateFocus(tabID: panel.tab.id, isFocused: true)
        #expect(isOn(panel))
        panel.viewModel.terminateAll()
        expectBalancedAndOff(panel)
    }

    @Test func theShellEndingTurnsItOff() async throws {
        let panel = try await makePanel()
        panel.session.isAtSecretPromptResult = true
        panel.viewModel.updateFocus(tabID: panel.tab.id, isFocused: true)
        #expect(isOn(panel))
        panel.session.isAtSecretPromptResult = false // An ended session is never at a prompt.
        panel.session.simulateExit(.exited(0))
        expectBalancedAndOff(panel)
    }

    @Test func aTabWithoutFocusIsNeverRead() async throws {
        let panel = try await makePanel()
        panel.session.isAtSecretPromptResult = true
        panel.session.simulateUserInput()
        panel.session.simulateAgentSignal(.output)
        #expect(panel.viewModel.secretPromptWatch.check == nil)
        #expect(panel.session.secretPromptReadCount == 0)
        #expect(controller.calls.isEmpty)
    }

    @Test func outsideTheKeyWindowItStaysOff() async throws {
        let panel = try await makePanel()
        panel.viewModel.secretPromptWatch.isInKeyWindow = { _ in false }
        panel.session.isAtSecretPromptResult = true
        panel.viewModel.updateFocus(tabID: panel.tab.id, isFocused: true)
        #expect(controller.calls.isEmpty)
        #expect(!panel.viewModel.showsSecureInput(tabID: panel.tab.id))
    }

    @Test func withTheSettingOffItIsNeverOnAndThePtyIsNeverRead() async throws {
        fixture.settings.set(false, for: AppSettings.terminalSecureInputAtPasswordPrompts)
        let panel = try await makePanel()
        panel.session.isAtSecretPromptResult = true
        panel.viewModel.updateFocus(tabID: panel.tab.id, isFocused: true)
        panel.session.simulateUserInput()
        panel.session.simulateAgentSignal(.output)
        await settle(panel)
        #expect(controller.calls.isEmpty)
        #expect(panel.session.secretPromptReadCount == 0)
        #expect(!panel.viewModel.showsSecureInput(tabID: panel.tab.id))
    }
}

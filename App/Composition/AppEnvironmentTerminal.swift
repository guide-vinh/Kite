import TerminalKit
import TerminalUI

/// The terminal's settings, secure input, notifications, editor links and session provider
/// (`AppEnvironment+Assembly`, `terminalParts`).
@MainActor
struct AppEnvironmentTerminal {
    let engine: TerminalEngineSettingsViewModel
    let secureInput: TerminalSecureInputCoordinator
    let behavior: TerminalBehaviorSettingsViewModel
    let attention: TerminalAttentionCenter
    let notificationSettings: TerminalNotificationSettingsViewModel
    /// Sends ⌘-clicked project files to the editor; its registry lookup is set once the registry exists.
    let linkRouter: TerminalEditorLinkRouter
    let provider: KiteTerminalSessionProvider
}

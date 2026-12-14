import Foundation

/// What the launch keyboard rule (`TerminalLaunchKeyboard`, `TerminalTabsViewModel+LaunchKeyboard`) needs from outside
/// the terminal panel, and the tab it holds back; set by the workspace, replaced in tests.
@MainActor
final class TerminalLaunchKeyboardHooks {
    /// Whether an editor tab had the keyboard last (the workspace's focus memory), written with every record.
    var editorHasKeyboard: @MainActor () -> Bool = { false }
    /// Called once the remembered tabs came back with the editor keeping the keyboard: the workspace gives it to the
    /// editor's active tab.
    var onEditorKeepsKeyboard: (@MainActor () -> Void)?
    /// The restored panel tab that does not take the keyboard on its own as it is shown, until the user selects a tab
    /// or a move claims the keyboard for it (`mayTakeFocus(tabID:)`); `nil` when none is held.
    var heldTabID: UUID?
}

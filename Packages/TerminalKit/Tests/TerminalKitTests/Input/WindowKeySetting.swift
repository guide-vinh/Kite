/// A switchable "window is key" value for `TerminalGridView.isWindowKey` (a test host cannot make a window key).
@MainActor
final class WindowKeySetting {
    var isKey = false
}

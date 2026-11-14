import Foundation

/// Edit > Copy Output of Last Command (brief 49 Peer 4, FR-TERM-23): the focused terminal's last command output on
/// the pasteboard through the app's `PasteboardWriting` (plain text). The text is never logged.
extension WorkspaceViewModel {
    /// Copies the focused terminal's last finished command output; `false`, and the pasteboard is left as it is,
    /// when there is none or it is empty.
    @discardableResult
    func copyLastTerminalOutput() -> Bool {
        guard let text = terminal.lastCommandOutput(), !text.isEmpty else {
            return false
        }
        services.fileActions.pasteboard.write(text)
        return true
    }
}

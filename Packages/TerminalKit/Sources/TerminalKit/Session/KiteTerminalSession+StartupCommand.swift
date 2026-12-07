import CoreKit

/// New AI Session's hold on the startup command (UX1-10) on Kite's own terminal: the gate decides, as for typing.
public extension KiteTerminalSession {
    func holdStartupCommand() {
        startupCommandGate.hold()
    }

    func replaceStartupCommand(with line: String) {
        startupCommandGate.replace(command: line)
    }

    func releaseStartupCommand(typing: Bool) {
        startupCommandGate.release(typing: typing)
    }

    /// `sendInput` directly, as the startup command: this is not the user typing, so `onUserInput` must not fire.
    func typeLine(_ line: String) {
        sendInput(Array(line.utf8) + [TerminalKitDefaults.returnKeyByte])
        logger.debug("Typed a line for the app")
    }
}

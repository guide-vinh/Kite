import CoreKit

/// New AI Session's hold on the startup command (UX1-10) on the SwiftTerm engine: the gate decides, as for typing.
public extension SwiftTermSession {
    func holdStartupCommand() {
        startupCommandGate.hold()
    }

    func releaseStartupCommand(typing: Bool) {
        startupCommandGate.release(typing: typing)
    }

    /// Straight to the process, as the startup command: this is not the user typing, so `onUserInput` must not fire.
    func typeLine(_ line: String) {
        let bytes = Array(line.utf8) + [TerminalKitDefaults.returnKeyByte]
        terminalView.process?.send(data: bytes[...])
        logger.debug("Typed a line for the app")
    }
}

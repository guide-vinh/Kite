import CoreKit

/// New AI Session's hold on the startup command (UX1-10) on Kite's own terminal: the gate decides, as for typing.
public extension KiteTerminalSession {
    func holdStartupCommand() {
        startupCommandGate.hold()
    }

    func releaseStartupCommand(typing: Bool) {
        startupCommandGate.release(typing: typing)
    }
}

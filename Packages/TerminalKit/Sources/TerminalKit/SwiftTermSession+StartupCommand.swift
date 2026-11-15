import CoreKit

/// New AI Session's hold on the startup command (UX1-10) on the SwiftTerm engine: the gate decides, as for typing.
public extension SwiftTermSession {
    func holdStartupCommand() {
        startupCommandGate.hold()
    }

    func releaseStartupCommand(typing: Bool) {
        startupCommandGate.release(typing: typing)
    }
}

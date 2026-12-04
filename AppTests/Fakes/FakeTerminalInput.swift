import CoreKit

/// One input a `FakeTerminalSession` received: an inserted text (a paste) or a pressed key.
enum FakeTerminalInput: Equatable {
    case text(String)
    case key(TerminalSessionKey)
}

import Foundation
import TerminalKit

/// What a `TerminalSurface` is created with; fixed for its life (every restart reuses it).
public struct TerminalEmbedConfiguration: Sendable, Equatable {
    /// The engine of the package default provider; ignored when the host injects its own session provider.
    public var engine: TerminalSurfaceEngine = .kite
    /// The Kite engine's options for the package default provider; ignored by SwiftTerm and by an injected provider.
    public var options: KiteTerminalOptions = .default
    /// `TERM_PROGRAM` and its version for the shell, built by the host from its own bundle; `nil` sets neither. Used
    /// by the package default provider.
    public var program: TerminalProgramIdentity?
    /// The `os.Logger` subsystem of the surface's logs and of the default provider's sessions (the host's bundle id).
    public var loggerSubsystem: String
    /// Where the shell starts, also after a restart.
    public var workingDirectory: URL
    /// The project folder whose ⌘-clicked files go to `TerminalEmbedHost.open(_:)`; `nil` (default): such links are
    /// not routed to the host.
    public var projectRoot: URL?

    /// The Kite engine with its default options, no `TERM_PROGRAM` and no project root.
    public init(loggerSubsystem: String, workingDirectory: URL) {
        self.loggerSubsystem = loggerSubsystem
        self.workingDirectory = workingDirectory
    }
}

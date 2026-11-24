/// Which terminal engine a `TerminalSurface` built with `init(configuration:host:)` runs.
public enum TerminalSurfaceEngine: Sendable, Equatable, CaseIterable {
    /// The package's own engine (`KiteTerminalSessionProvider`).
    case kite
    /// SwiftTerm (`SwiftTermSessionProvider`).
    case swiftTerm
}

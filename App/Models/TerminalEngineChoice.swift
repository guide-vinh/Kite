/// Which terminal engine new terminal tabs use (ADR 0031 D11). Kite's own terminal is the default since G1 passed
/// (`AppSettings.terminalEngine`); SwiftTerm stays selectable until TE-MIG-05. A running tab keeps the engine it was
/// created with.
enum TerminalEngineChoice: String, Codable, Sendable, CaseIterable {
    /// The SwiftTerm-based terminal (`SwiftTermSessionProvider`).
    case swiftTerm
    /// Kite's own terminal (`KiteTerminalSessionProvider`), shown in Settings as "Kite terminal" (the default).
    case kite
}

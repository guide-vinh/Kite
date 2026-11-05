/// Which terminal engine new terminal tabs use (ADR 0031 D11). SwiftTerm stays the default until Kite's own terminal
/// leaves beta; a running tab keeps the engine it was created with.
enum TerminalEngineChoice: String, Codable, Sendable, CaseIterable {
    /// The SwiftTerm-based terminal (`SwiftTermSessionProvider`).
    case swiftTerm
    /// Kite's own terminal (`KiteTerminalSessionProvider`), shown in Settings as "Kite terminal (beta)".
    case kite
}

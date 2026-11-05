import CoreKit

/// The terminal provider the App hands to every window: it asks `engine` at each `makeSession` and forwards to the
/// SwiftTerm or the Kite provider, so a Settings change applies to the next new tab while running tabs keep the engine
/// they were created with (ADR 0031 D11, TE-MIG-01).
@MainActor
struct EngineSwitchingTerminalSessionProvider: TerminalSessionProvider {
    private let swiftTerm: any TerminalSessionProvider
    private let kite: any TerminalSessionProvider
    private let engine: @MainActor () -> TerminalEngineChoice

    /// `engine` is read once per new session (the `terminal.engine` setting in the app).
    init(
        swiftTerm: any TerminalSessionProvider,
        kite: any TerminalSessionProvider,
        engine: @escaping @MainActor () -> TerminalEngineChoice
    ) {
        self.swiftTerm = swiftTerm
        self.kite = kite
        self.engine = engine
    }

    func makeSession(configuration: TerminalConfiguration) -> any TerminalSession {
        switch engine() {
        case .swiftTerm:
            swiftTerm.makeSession(configuration: configuration)
        case .kite:
            kite.makeSession(configuration: configuration)
        }
    }
}

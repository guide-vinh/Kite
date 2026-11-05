import CoreKit
import Foundation

/// Creates `KiteTerminalSession`s (Kite's own terminal, ADR 0031 D11). `options` is read for every new session, so a
/// Settings change applies to the next tab; running sessions keep theirs.
@MainActor
public struct KiteTerminalSessionProvider: TerminalSessionProvider {
    private let loggerFactory: LoggerFactory
    private let foregroundInspector: any ForegroundProcessInspecting
    private let options: @MainActor () -> KiteTerminalOptions

    public init(
        loggerFactory: LoggerFactory,
        foregroundInspector: any ForegroundProcessInspecting = LibprocForegroundProcessInspector(),
        options: @escaping @MainActor () -> KiteTerminalOptions = { .default }
    ) {
        self.loggerFactory = loggerFactory
        self.foregroundInspector = foregroundInspector
        self.options = options
    }

    public func makeSession(configuration: TerminalConfiguration) -> any TerminalSession {
        KiteTerminalSession(
            configuration: configuration,
            options: options(),
            logger: loggerFactory.logger(for: .terminalKit),
            locale: .current,
            foregroundInspector: foregroundInspector
        )
    }
}

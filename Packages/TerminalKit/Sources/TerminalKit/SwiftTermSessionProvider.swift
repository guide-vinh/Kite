import CoreKit
import Foundation

/// Creates `SwiftTermSession`s with the default (denying) OSC 52 clipboard-write policy.
@MainActor
public struct SwiftTermSessionProvider: TerminalSessionProvider {
    private let loggerFactory: LoggerFactory
    private let foregroundInspector: any ForegroundProcessInspecting

    public init(
        loggerFactory: LoggerFactory,
        foregroundInspector: any ForegroundProcessInspecting = LibprocForegroundProcessInspector()
    ) {
        self.loggerFactory = loggerFactory
        self.foregroundInspector = foregroundInspector
    }

    public func makeSession(configuration: TerminalConfiguration) -> any TerminalSession {
        SwiftTermSession(
            configuration: configuration,
            logger: loggerFactory.logger(for: .terminalKit),
            locale: .current,
            foregroundInspector: foregroundInspector
        )
    }
}

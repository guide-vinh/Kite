import CoreKit
import Foundation

/// Creates `SwiftTermSession`s with the default (denying) OSC 52 clipboard-write policy.
@MainActor
public struct SwiftTermSessionProvider: TerminalSessionProvider {
    private let loggerFactory: LoggerFactory

    public init(loggerFactory: LoggerFactory) {
        self.loggerFactory = loggerFactory
    }

    public func makeSession(configuration: TerminalConfiguration) -> any TerminalSession {
        SwiftTermSession(
            configuration: configuration,
            logger: loggerFactory.logger(for: .terminalKit),
            locale: .current
        )
    }
}

import CoreKit
import Foundation
import os

/// What every part of the composition root reads: the bundle, the process environment, the loggers, the launch timer
/// and the settings store. Built first in `AppEnvironment.init` (`+Assembly`); no behaviour of its own.
@MainActor
struct AppEnvironmentContext {
    let bundle: Bundle
    /// The process environment, with the live-check copy's fixture shell in Debug builds (`LiveCheckShellPolicy`).
    let processEnvironment: [String: String]
    let appName: String
    /// The logger subsystem: the bundle id, or the process name when the bundle has none.
    let subsystem: String
    let loggerFactory: LoggerFactory
    /// The app category's logger.
    let logger: Logger
    let isUnderTest: Bool
    let launchTimer: LaunchTimer
    let settingsErrors: SettingsErrorCenter
    let store: any SettingsStore
}

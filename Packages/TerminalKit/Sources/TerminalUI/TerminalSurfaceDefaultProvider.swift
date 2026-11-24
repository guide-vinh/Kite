import AppKit
import CoreKit
import Foundation
import TerminalKit

/// The session provider of `TerminalSurface.init(configuration:host:)`: the engine `configuration.engine` names, its
/// logs under the host's subsystem, ⌘-clicked project files sent to the host (revealed in Finder when it declines).
@MainActor
enum TerminalSurfaceDefaultProvider {
    static func make(
        configuration: TerminalEmbedConfiguration, host: any TerminalEmbedHost
    ) -> any TerminalSessionProvider {
        let loggers = LoggerFactory(subsystem: configuration.loggerSubsystem)
        let options = configuration.options
        let openFile: @MainActor (TerminalEditorLink) -> Void = { [weak host] link in
            if host?.open(link) != true {
                NSWorkspace.shared.activateFileViewerSelecting([link.fileURL])
            }
        }
        switch configuration.engine {
        case .kite:
            return KiteTerminalSessionProvider(
                loggerFactory: loggers, options: { options }, openFileInEditor: openFile,
                program: configuration.program
            )
        case .swiftTerm:
            return SwiftTermSessionProvider(
                loggerFactory: loggers, openFileInEditor: openFile, program: configuration.program
            )
        }
    }
}

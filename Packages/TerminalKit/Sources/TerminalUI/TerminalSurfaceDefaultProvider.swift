import AppKit
import CoreKit
import Foundation
import TerminalKit

/// The session provider of `TerminalSurface.init(configuration:host:)`: Kite's own engine with `configuration.options`, its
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
        return KiteTerminalSessionProvider(
            loggerFactory: loggers, options: { options }, openFileInEditor: openFile,
            program: configuration.program
        )
    }
}

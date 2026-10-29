import AppKit
import CoreKit
import Foundation

/// Builds the configuration of a new terminal session from Settings and the project root.
///
/// Settings are read for every new session, so a changed font applies to the next tab.
@MainActor
struct TerminalConfigurationFactory {
    let settings: any SettingsStore
    let projectRoot: URL

    func configuration(for environment: ShellEnvironment) -> TerminalConfiguration {
        let fontSize = settings.value(for: AppSettings.terminalFontSize)
        let storedName = settings.value(for: AppSettings.terminalFontName)
        let fontName = storedName ?? Self.systemMonospacedFontName(size: fontSize)
        return TerminalConfiguration(
            workingDirectory: projectRoot,
            shellEnvironment: environment,
            fontName: fontName,
            fontSize: fontSize
        )
    }

    /// The name of the system monospaced font, used when Settings name no font.
    static func systemMonospacedFontName(size: Double) -> String {
        NSFont.monospacedSystemFont(ofSize: CGFloat(size), weight: .regular).fontName
    }
}

import AppKit
import CoreKit
import Foundation

/// Builds the configuration of a new terminal session from the appearance settings and the project root.
///
/// The font is read from the shared settings model for every new session, so a new tab always starts with the font
/// the open tabs were just given (`TerminalTabsViewModel` applies a change to them).
@MainActor
struct TerminalConfigurationFactory {
    let appearance: AppearanceSettingsViewModel
    let projectRoot: URL

    /// - Parameters:
    ///   - theme: the terminal colors for the current appearance; `nil` keeps the terminal's defaults.
    ///   - workingDirectory: where the shell starts; `nil` = the project root.
    func configuration(
        for environment: ShellEnvironment,
        theme: TerminalTheme? = nil,
        workingDirectory: URL? = nil
    ) -> TerminalConfiguration {
        TerminalConfiguration(
            workingDirectory: workingDirectory ?? projectRoot,
            shellEnvironment: environment,
            fontName: appearance.resolvedTerminalFontName,
            fontSize: appearance.terminalFontSize,
            theme: theme
        )
    }

    /// The name of the system monospaced font, used when Settings name no font.
    static func systemMonospacedFontName(size: Double) -> String {
        NSFont.monospacedSystemFont(ofSize: CGFloat(size), weight: .regular).fontName
    }
}

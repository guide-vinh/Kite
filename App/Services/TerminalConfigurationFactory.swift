import AppKit
import CoreKit
import Foundation

/// Builds the configuration of a new terminal session from the appearance settings (font, cursor) and the project root
/// (also passed as `projectRoot`, so Kite's terminal opens ⌘-clicked project files in the editor).
///
/// The font is read from the shared settings model for every new session, so a new tab always starts with the font
/// the open tabs were just given (`TerminalTabsViewModel` applies a change to them).
@MainActor
struct TerminalConfigurationFactory {
    let appearance: AppearanceSettingsViewModel
    let projectRoot: URL
    /// The shell integration of a new session, read at each new tab: while the setting is on (FR-TERM-19) the
    /// installed setup or the install's error (S2), else `nil`.
    var shellIntegration: @MainActor () -> Result<ShellIntegrationSetup, ShellIntegrationError>? = { nil }

    /// - Parameters:
    ///   - theme: the terminal colors for the current appearance; `nil` keeps the terminal's defaults.
    ///   - workingDirectory: where the shell starts; `nil` = the project root.
    ///   - startupCommand: the line typed at the shell's first prompt, New AI Session's only.
    ///   - restoredScrollback: a restored tab's output and its save time, shown above the first prompt (FR-TERM-25).
    func configuration(
        for environment: ShellEnvironment,
        theme: TerminalTheme? = nil,
        workingDirectory: URL? = nil,
        startupCommand: String? = nil,
        restoredScrollback: TerminalSavedScrollback? = nil
    ) -> TerminalConfiguration {
        let integration = shellIntegration()
        return TerminalConfiguration(
            workingDirectory: workingDirectory ?? projectRoot,
            shellEnvironment: environment,
            fontName: appearance.resolvedTerminalFontName,
            fontSize: appearance.terminalFontSize,
            theme: theme,
            projectRoot: projectRoot,
            startupCommand: startupCommand,
            cursor: appearance.terminalCursor,
            shellIntegration: integration.flatMap { try? $0.get() }, // The failure is passed on just below.
            shellIntegrationFailure: integration.flatMap(Self.failure(of:)),
            restoredScrollback: restoredScrollback
        )
    }

    private static func failure(of result: Result<ShellIntegrationSetup, ShellIntegrationError>)
        -> ShellIntegrationError?
    {
        guard case let .failure(error) = result else {
            return nil
        }
        return error
    }

    /// The name of the system monospaced font, used when Settings name no font.
    static func systemMonospacedFontName(size: Double) -> String {
        NSFont.monospacedSystemFont(ofSize: CGFloat(size), weight: .regular).fontName
    }
}

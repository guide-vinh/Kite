import AppKit
import CoreKit
import Darwin
import Foundation
import TerminalKit
import TerminalUI

/// The demo's host of its one terminal: the user's shell with this app's own environment, the system monospaced font,
/// the engine's default colors, no shell integration and no secure input coordinator.
@MainActor
final class DemoHost: TerminalEmbedHost {
    var appearance: TerminalAppearance

    init(fontSize: Double = DemoLayout.defaultFontSize) {
        let font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        appearance = TerminalAppearance(fontName: font.fontName, fontSize: fontSize, theme: nil)
    }

    /// `$SHELL`, else the account's shell (`getpwuid`), with this process's own variables. No login-shell capture:
    /// the shell itself starts as a login shell, so its profile still sets PATH. Returns at once (never waits).
    func shellEnvironment() async -> ShellEnvironment? {
        ShellEnvironment(
            shell: Self.userShell(), variables: ProcessInfo.processInfo.environment, source: .loginShell
        )
    }

    /// The user's shell, or `nil` when neither `$SHELL` nor the account's shell is an executable file.
    nonisolated static func userShell() -> URL? {
        var candidates = [ProcessInfo.processInfo.environment["SHELL"]]
        if let entry = getpwuid(getuid()), let shell = entry.pointee.pw_shell {
            candidates.append(String(cString: shell))
        }
        return candidates.compactMap(\.self)
            .first { !$0.isEmpty && FileManager.default.isExecutableFile(atPath: $0) }
            .map { URL(filePath: $0, directoryHint: .notDirectory) }
    }

    /// Declines: the package default reveals a ⌘-clicked file in Finder.
    func open(_: TerminalEditorLink) -> Bool {
        false
    }

    /// The demo connects no `TerminalSecureInputCoordinator`, so it asks for none.
    var securesPasswordPrompts: Bool {
        false
    }

    var shellIntegration: Result<ShellIntegrationSetup, ShellIntegrationError>? {
        nil
    }
}

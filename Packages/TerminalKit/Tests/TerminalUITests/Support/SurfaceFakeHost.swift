import CoreKit
import Foundation
import TerminalKit
import TerminalUI

/// A `TerminalEmbedHost` with scripted answers; the default `sessionConfiguration` builds every configuration.
@MainActor
final class SurfaceFakeHost: TerminalEmbedHost {
    /// What `shellEnvironment()` returns; `nil` until the test sets it (then a waiting call returns it).
    var environment: ShellEnvironment?
    var appearance = TerminalAppearance(fontName: "Menlo", fontSize: 12)
    var securesPasswordPrompts = false
    var shellIntegration: Result<ShellIntegrationSetup, ShellIntegrationError>?
    private(set) var openedLinks: [TerminalEditorLink] = []
    private(set) var environmentRequests = 0

    init(environment: ShellEnvironment? = SurfaceFakeHost.zsh) {
        self.environment = environment
    }

    private static let pollInterval = Duration.milliseconds(5)

    static let zsh = ShellEnvironment(
        shell: URL(fileURLWithPath: "/bin/zsh"), variables: [:], source: .loginShell
    )

    func shellEnvironment() async -> ShellEnvironment? {
        environmentRequests += 1
        while environment == nil, !Task.isCancelled {
            // A cancelled sleep only ends the wait early; the loop then sees the cancellation.
            try? await Task.sleep(for: Self.pollInterval)
        }
        return environment
    }

    func open(_ link: TerminalEditorLink) -> Bool {
        openedLinks.append(link)
        return true
    }
}

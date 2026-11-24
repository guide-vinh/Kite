import SwiftUI

/// A minimal host of the embeddable terminal (TEMB, docs/DECISIONS.md 2026-11-24): one window, one terminal in the
/// home folder. It depends on the `TerminalUI` package product only (`scripts/check-demo-dependencies.sh`).
@main
struct TerminalEmbedDemoApp: App {
    @State private var terminal = DemoTerminal(workingDirectory: FileManager.default.homeDirectoryForCurrentUser)

    var body: some Scene {
        Window(Text("demo.window.title", bundle: DemoTerminal.bundle), id: Self.windowID) {
            DemoWindowContent(terminal: terminal)
                .task { terminal.surface.start() }
        }
    }

    private static let windowID = "terminal"
}

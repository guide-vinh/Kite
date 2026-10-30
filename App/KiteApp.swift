import SwiftUI

/// Two scenes: the Welcome window (first, so it opens at launch) and one window per project, keyed by the project's
/// canonical folder URL. The menu commands are added once, for the whole app; they act on the key window.
@main
struct KiteApp: App {
    @State private var environment = AppEnvironment()
    @NSApplicationDelegateAdaptor private var appDelegate: KiteAppDelegate

    var body: some Scene {
        Window(environment.appName, id: AppEnvironment.welcomeWindowID) {
            RootView(viewModel: environment.projectPicker)
                .task {
                    await startEnvironment()
                }
        }
        .windowChromeToolbarStyle()
        .defaultSize(width: Layout.windowDefaultWidth, height: Layout.windowDefaultHeight)
        .commands {
            ProjectCommands(viewModel: environment.projectPicker)
            TerminalCommands()
            EditorCommands()
            FileCommands()
        }

        WindowGroup(id: AppEnvironment.projectWindowID, for: URL.self) { $url in
            ProjectWindowView(url: url, picker: environment.projectPicker, workspaces: environment.workspaces)
                .task {
                    await startEnvironment()
                }
        }
        .windowChromeToolbarStyle()
        .defaultSize(width: Layout.windowDefaultWidth, height: Layout.windowDefaultHeight)
    }

    /// Every window records the first-window launch time (recorded once) and resolves the login-shell environment
    /// (single-flight: the shell runs once per app run).
    private func startEnvironment() async {
        environment.launchTimer.recordFirstWindow()
        appDelegate.terminationGuard = environment.terminationGuard
        await environment.start()
    }
}

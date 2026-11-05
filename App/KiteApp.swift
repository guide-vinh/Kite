import SwiftUI

/// Three scenes: the Welcome window (first, so it opens at launch), one window per project, keyed by the project's
/// canonical folder URL, and the Settings window. The menu commands are added once, for the whole app; they act on
/// the key window.
@main
struct KiteApp: App {
    @State private var environment = AppEnvironment()
    @NSApplicationDelegateAdaptor private var appDelegate: KiteAppDelegate

    var body: some Scene {
        Window(environment.appName, id: AppEnvironment.welcomeWindowID) {
            RootView(viewModel: environment.projectPicker)
                .appTheme(environment.appearanceSettings)
                .task {
                    await startEnvironment()
                }
        }
        .windowChromeToolbarStyle()
        .windowResizability(.contentSize)
        .defaultSize(width: Layout.welcomeWindowWidth, height: Layout.welcomeWindowHeight)
        .commands {
            ProjectCommands(viewModel: environment.projectPicker)
            TerminalCommands()
            EditorCommands()
            EditorTabCommands()
            FileCommands()
            SearchCommands()
            ViewCommands(appearance: environment.appearanceSettings)
            ProjectRailCommands(rail: environment.projectRail)
        }

        WindowGroup(id: AppEnvironment.projectWindowID, for: URL.self) { $url in
            ProjectWindowView(
                url: url, picker: environment.projectPicker, workspaces: environment.workspaces,
                rail: environment.projectRail, windowSwitcher: environment.projectWindowSwitcher
            )
            .appTheme(environment.appearanceSettings)
            .task {
                await startEnvironment()
            }
        }
        .windowChromeToolbarStyle()
        .defaultSize(width: Layout.windowDefaultWidth, height: Layout.windowDefaultHeight)

        // The system Settings scene: its menu item and ⌘, come from SwiftUI (no `ShortcutRegistry` entry).
        Settings {
            SettingsView(general: environment.generalSettings, terminal: environment.terminalSettings)
                .appTheme(environment.appearanceSettings)
                .environment(environment.terminalEngineSettings)
        }
    }

    /// Every window records the first-window launch time (recorded once) and resolves the login-shell environment
    /// (single-flight: the shell runs once per app run). The app delegate gets the termination guard and the ⌘= alias
    /// of View > Bigger once.
    private func startEnvironment() async {
        environment.launchTimer.recordFirstWindow()
        appDelegate.terminationGuard = environment.terminationGuard
        if appDelegate.codeFontBiggerAlias == nil {
            appDelegate.codeFontBiggerAlias = CodeFontBiggerAlias(appearance: environment.appearanceSettings)
        }
        await environment.start()
    }
}

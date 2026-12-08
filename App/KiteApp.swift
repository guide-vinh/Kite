import SwiftUI

/// Four scenes: the Welcome window (first, so it opens at launch; it asks for the Terms & Conditions first, TERMS), the
/// project windows, each keyed by its `ProjectWindowID` (it holds one or more projects, `ProjectWindowsModel`), the
/// read-only terms window and the Settings window. The menu commands are added once, for the whole app; they act on the
/// key window.
@main
struct KiteApp: App {
    @State private var environment = AppEnvironment()
    @NSApplicationDelegateAdaptor private var appDelegate: KiteAppDelegate

    var body: some Scene {
        Window(environment.appName, id: AppEnvironment.welcomeWindowID) {
            RootView(viewModel: environment.projectPicker)
                .environment(\.projectWindowRouter, environment.projectWindowRouter)
                .environment(\.droppedItems, environment.droppedItems)
                .environment(\.coordinatorIntro, environment.coordinatorIntro)
                .environment(\.projectIcons, environment.projectIcons)
                .environment(\.terms, environment.terms)
                .appTheme(environment.appearanceSettings)
                .keymap(environment.keymapSettings)
                .task {
                    await startEnvironment()
                }
        }
        .windowChromeToolbarStyle()
        .windowResizability(.contentSize)
        // A scene has no environment: its default size is the Medium one. The window is `.contentSize`, so the
        // content's frame (scaled, `RootView`) sets the real size.
        .defaultSize(width: Layout.welcomeWindowWidth.base, height: Layout.welcomeWindowHeight.base)
        .commands {
            let keymap = environment.keymapSettings.keymap // Observed: a new preset rebuilds the commands.
            UpdateCommands(updates: environment.updates)
            TermsCommands(terms: environment.terms)
            ProjectCommands(
                keymap: keymap,
                viewModel: environment.projectPicker,
                router: environment.projectWindowRouter,
                files: environment.fileOpener
            )
            TerminalCommands(
                keymap: keymap, worktrees: environment.worktrees, router: environment.projectWindowRouter,
                handoff: environment.hubHandoff
            )
            EditorCommands(keymap: keymap)
            EditorTabCommands(keymap: keymap)
            FileCommands(keymap: keymap, switcher: environment.projectSwitcher)
            // After FileCommands: `after: .newItem` groups keep this order, so Close follows Move to Trash.
            CloseCommands(keymap: keymap)
            SearchCommands(keymap: keymap)
            EditorLineCommands(keymap: keymap)
            ViewCommands(keymap: keymap, appearance: environment.appearanceSettings)
            // Before EditorViewCommands: SwiftUI stacks `before: .toolbar` groups upward (View > Markdown Preview is
            // shown under Show Whitespace).
            PreviewCommands(keymap: keymap)
            EditorFoldCommands(keymap: keymap) // Between them: View > Soft Wrap…, Fold…, Markdown Preview.
            EditorViewCommands(appearance: environment.appearanceSettings)
            // Between them: View > Previous / Next Prompt sits under Tool Windows, above Soft Wrap (brief 49 P4).
            TerminalBlockCommands(keymap: keymap)
            ToolWindowCommands(keymap: keymap)
            GitCommands(keymap: keymap, worktrees: environment.worktrees)
            ProjectRailCommands(
                keymap: keymap, rail: environment.projectRail, switcher: environment.projectSwitcher,
                router: environment.projectWindowRouter, coordinator: environment.coordinatorIntro,
                dashboard: environment.hubDashboard
            )
            SessionsBoardCommands(keymap: keymap, board: environment.sessionsBoard)
        }

        WindowGroup(id: AppEnvironment.projectWindowID, for: ProjectWindowID.self) { $windowID in
            ProjectWindowView(
                windowID: windowID, windows: environment.projectWindows, picker: environment.projectPicker,
                workspaces: environment.workspaces, rail: environment.projectRail,
                windowSwitcher: environment.projectWindowSwitcher, projectSwitcher: environment.projectSwitcher
            )
            .environment(\.projectWindowRouter, environment.projectWindowRouter)
            .environment(\.droppedItems, environment.droppedItems)
            .environment(\.coordinatorIntro, environment.coordinatorIntro)
            .environment(\.worktreeActions, environment.worktrees)
            .environment(\.repositoryTrust, environment.repositoryTrust)
            .environment(\.hubHandoff, environment.hubHandoff)
            .environment(\.sessionsBoard, environment.sessionsBoard)
            .environment(\.hubDashboard, environment.hubDashboard)
            .environment(\.projectIcons, environment.projectIcons)
            .appTheme(environment.appearanceSettings)
            .keymap(environment.keymapSettings)
            .task {
                await startEnvironment()
            }
        }
        .windowChromeToolbarStyle()
        .defaultSize(width: Layout.windowDefaultWidth, height: Layout.windowDefaultHeight)

        // Kite → Terms & Conditions… (TERMS): read-only, opened only from the menu; not listed in the Window menu.
        Window(Text("terms.title", tableName: "Terms"), id: AppEnvironment.termsWindowID) {
            TermsWindowContent()
                .appTheme(environment.appearanceSettings)
        }
        .windowResizability(.contentSize)
        .commandsRemoved()

        // The system Settings scene: its menu item and ⌘, come from SwiftUI (listed as fixed in Settings → Keymap,
        // `FixedShortcut`).
        Settings {
            SettingsView(
                general: environment.generalSettings,
                terminal: environment.terminalSettings,
                keymap: environment.keymapSettings,
                navigation: environment.settingsNavigation
            )
            .appTheme(environment.appearanceSettings)
            .keymap(environment.keymapSettings)
            .environment(environment.terminalEngineSettings)
            .environment(environment.terminalBehaviorSettings)
            .environment(environment.terminalNotificationSettings)
            .environment(environment.updates)
            .environment(environment.menuBar.viewModel)
            .environment(environment.chatSettings)
        }
    }

    /// Every window records the first-window launch time (recorded once) and resolves the login-shell environment
    /// (single-flight: the shell runs once per app run). The app delegate gets the termination guard, the handler of
    /// folders and files from the system, the hidden alias items (View > Bigger's ⌘=, the Changes tool window's ⌘9),
    /// the keymap menu refresher and the double-⇧ monitor (installed then) once.
    private func startEnvironment() async {
        environment.launchTimer.recordFirstWindow()
        appDelegate.terminationGuard = environment.terminationGuard
        installDelegateHandlers()
        environment.terminalAttention.startObservingActivation() // Once: later calls do nothing.
        environment.terminalSecureInput.startObserving() // Once: later calls do nothing.
        environment.menuBar.start() // The menu bar icon (step 51). Once: later calls do nothing.
        environment.recentsAvailability.start() // Open Recent follows deleted folders (AUDIT3 WL3). Once.
        installKeyMonitors()
        await environment.start()
    }

    /// The handler of folders and files from the system, the Dock reopen, the hidden alias items and the keymap menu
    /// refresher, installed on the app delegate once.
    private func installDelegateHandlers() {
        if appDelegate.openItems == nil {
            let environment = environment
            appDelegate.openItems = { items in
                Task {
                    await environment.terms.waitUntilAccepted() // TERMS: nothing opens before they are accepted.
                    await environment.openSystemItems(items)
                }
            }
        }
        if appDelegate.reopenApp == nil {
            let router = environment.projectWindowRouter
            appDelegate.reopenApp = { router.reopenApp() }
        }
        if appDelegate.menuAliases.isEmpty {
            let keymapSettings = environment.keymapSettings
            appDelegate.menuAliases = [
                CodeFontBiggerAlias(keymapSettings: keymapSettings, mainMenu: { NSApp.mainMenu }),
                ChangesToolWindowAlias(keymapSettings: keymapSettings, mainMenu: { NSApp.mainMenu }),
            ]
        }
        if appDelegate.keymapMenuRefresher == nil {
            let delegate = appDelegate
            appDelegate.keymapMenuRefresher = MainMenuKeymapRefresher(
                keymapSettings: environment.keymapSettings,
                mainMenu: { NSApp.mainMenu },
                didRefresh: { [weak delegate] menu in delegate?.installAliases(in: menu) }
            )
        }
    }

    /// The double-⇧, project cycle and close key monitors and the title-band double-click monitor, installed on the
    /// app delegate once.
    private func installKeyMonitors() {
        if appDelegate.doubleShiftMonitor == nil {
            appDelegate.doubleShiftMonitor = environment.doubleShiftMonitor
        }
        if appDelegate.projectCycleKeyMonitor == nil {
            appDelegate.projectCycleKeyMonitor = environment.makeProjectCycleKeyMonitor()
        }
        if appDelegate.closeKeyMonitor == nil {
            appDelegate.closeKeyMonitor = environment.makeCloseKeyMonitor()
        }
        if appDelegate.titlebarDoubleClickMonitor == nil {
            appDelegate.titlebarDoubleClickMonitor = environment.makeTitlebarDoubleClickMonitor()
        }
    }
}

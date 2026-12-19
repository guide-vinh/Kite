import CoreKit
import EditorKit
import Foundation
import TerminalKit

/// The one place where every settings key and its default value is defined.
///
/// Named `AppSettings` (not `Settings`) so it does not shadow SwiftUI's `Settings` scene.
enum AppSettings {
    /// Recently opened project folders, most recent first.
    static let recentProjects = SettingsKey<[URL]>(name: "projects.recent", defaultValue: [])
    /// The open project folders, in rail order (still written by `WorkspaceRegistry`). Launch reads it only to migrate
    /// it into `projectWindows` when that was never written.
    static let openProjects = SettingsKey<[URL]>(name: "projects.open", defaultValue: [])
    /// Legacy (single-window builds): the project folder opened last. No longer written except to clear it once it
    /// has been migrated into `openProjects` on launch.
    static let lastOpenedProject = SettingsKey<URL?>(name: "projects.lastOpened", defaultValue: nil)
    /// Width of the workspace sidebar, in points.
    static let sidebarWidth = SettingsKey<Double>(
        name: "layout.sidebarWidth",
        defaultValue: Layout.sidebarDefaultWidth
    )
    /// Height of the workspace bottom panel, in points.
    static let bottomPanelHeight = SettingsKey<Double>(
        name: "layout.bottomPanelHeight",
        defaultValue: Layout.bottomPanelDefaultHeight
    )
    /// Whether the sidebar column (the Files and Changes tool windows) is shown. Read when a window opens,
    /// written on every show / hide (`ToolWindowsViewModel`).
    static let sidebarVisible = SettingsKey<Bool>(name: "toolWindows.sidebarVisible", defaultValue: true)
    /// The sidebar tool window shown in the sidebar column (its segment).
    static let sidebarToolWindow = SettingsKey<SidebarTab>(name: "toolWindows.sidebarTab", defaultValue: .files)
    /// Whether the Terminal tool window (the bottom panel) is shown.
    static let terminalVisible = SettingsKey<Bool>(name: "toolWindows.terminalVisible", defaultValue: true)
    /// Whether the file tree shows hidden files.
    static let showHiddenFiles = SettingsKey<Bool>(name: "fileTree.showHiddenFiles", defaultValue: false)
    /// Whether the file tree hides files ignored by `.gitignore`.
    static let respectGitignore = SettingsKey<Bool>(name: "fileTree.respectGitignore", defaultValue: true)
    /// Terminal font family; `nil` means the system monospaced font.
    static let terminalFontName = SettingsKey<String?>(name: "terminal.fontName", defaultValue: nil)
    /// Terminal font size, in points.
    static let terminalFontSize = SettingsKey<Double>(
        name: "terminal.fontSize",
        defaultValue: Layout.terminalDefaultFontSize
    )
    /// Editor font size, in points; `nil` (nothing stored yet) means "the stored terminal size": builds before the
    /// editor had its own size drew it in the terminal size, so an existing user sees no change until the editor
    /// size is first edited (Settings stepper, View > Bigger / Smaller / Actual Size), which stores a value.
    static let editorFontSize = SettingsKey<Double?>(name: "editor.fontSize", defaultValue: nil)
    /// Text size of the sidebar lists (file tree, Changes, Search) and the tab strip labels.
    static let sidebarTextSize = SettingsKey<SidebarTextSize>(
        name: "appearance.sidebarTextSize",
        defaultValue: .medium
    )
    /// Text size of the whole interface (sidebar, tabs, popups, rail, Welcome, Settings); the editor and terminal keep
    /// their own sizes. The only place that names the default (Medium: today's look).
    static let uiTextSize = SettingsKey<UITextSize>(name: "appearance.textSize", defaultValue: .medium)
    /// Whether the editor soft-wraps long lines (off: horizontal scrolling): the default of each tab, which View > Soft
    /// Wrap changes per tab (Settings > Editor > Soft wrap by default). The editor font family is the terminal
    /// font family (`terminalFontName`); its size is `editorFontSize`.
    static let editorWrapsLines = SettingsKey<Bool>(name: "editor.wrapsLines", defaultValue: false)
    /// The editor tabs open per project (files in strip order, preview flags, active tab), most recently written
    /// project first; at most `Limits.maxRememberedEditorTabProjects` projects. Restored when the project opens.
    static let editorOpenTabs = SettingsKey<[EditorTabsRecord]>(name: "editor.openTabs", defaultValue: [])
    /// Whether a single click (tree, Changes list, search result) opens the preview tab, which the next single click
    /// replaces (off, the default: a single click opens a permanent tab). Read at each open.
    static let editorUsesPreviewTab = SettingsKey<Bool>(name: "editor.usesPreviewTab", defaultValue: false)
    /// How diff tabs lay out a file's changes: unified (the default) or split.
    static let diffViewStyle = SettingsKey<DiffViewStyle>(name: "diff.viewStyle", defaultValue: .unified)
    /// Columns per tab stop and indentation level in the editor.
    static let editorTabWidth = SettingsKey<Int>(name: "editor.tabWidth", defaultValue: Layout.editorDefaultTabWidth)
    /// The app theme (UI palette, and the terminal palette while `terminalTheme` matches it). The only place that
    /// names the default theme.
    static let appTheme = SettingsKey<ThemeID>(name: "appearance.theme", defaultValue: .kiteSky)
    /// Light, dark or the system appearance, app-wide.
    static let appearance = SettingsKey<AppearancePreference>(name: "appearance.mode", defaultValue: .system)
    /// Whether the window's shell is glass (on, the default) or the flat theme colours (off; Settings > Appearance >
    /// Transparency, Floating Glass spec §15 Q2). The system's Reduce Transparency forces flat whatever this says.
    static let usesTransparency = SettingsKey<Bool>(name: "appearance.usesTransparency", defaultValue: true)
    /// Whether the editor shows the active file's path bar (breadcrumb) under its tab band (Settings > Appearance >
    /// Show path bar; Floating Glass spec §2).
    static let showsPathBar = SettingsKey<Bool>(name: "editor.showsPathBar", defaultValue: true)
    /// The terminal palette: the app theme's own, or a specific theme's.
    static let terminalTheme = SettingsKey<TerminalThemeChoice>(name: "terminal.theme", defaultValue: .matchAppTheme)
    /// The keymap preset every menu and key handler reads (Settings → Keymap). The only place that names the default
    /// preset.
    static let keymapPreset = SettingsKey<KeymapPreset>(name: "keymap.preset", defaultValue: .jetBrains)
    /// Which Option key the Kite terminal sends as Meta (left by default, DECISIONS Q3). Kite terminal only.
    static let terminalOptionAsMeta = SettingsKey<KiteOptionAsMeta>(name: "terminal.optionAsMeta", defaultValue: .left)
    /// Lines of scrollback a terminal keeps (DECISIONS Q1; default 20,000, DECISIONS 2026-11-16); clamped to
    /// `KiteTerminalOptions.scrollbackLineRange` when read. New tabs, and open tabs.
    static let terminalScrollbackLines = SettingsKey<Int>(
        name: "terminal.scrollbackLines",
        defaultValue: Limits.defaultScrollbackLines
    )
    /// Whether typing in a Kite terminal scrolls it back to the bottom while scrolled up (on by default). Read for each
    /// new tab. Kite terminal only.
    static let terminalScrollToBottomOnInput = SettingsKey<Bool>(
        name: "terminal.scrollToBottomOnInput",
        defaultValue: true
    )
    /// Whether Shift-Return in a terminal sends ESC CR, the new line of Claude Code's prompt (on by default, Supervisor
    /// decision 2026-11-14); off: Shift-Return sends a plain Return. Read at each key, so open tabs follow.
    static let terminalShiftReturnSendsNewline = SettingsKey<Bool>(
        name: "terminal.shiftReturnSendsNewline",
        defaultValue: true
    )
    /// Whether finishing a mouse selection in a terminal copies it (off by default). Read at each selection,
    /// so open tabs follow.
    static let terminalCopiesOnSelect = SettingsKey<Bool>(name: "terminal.copiesOnSelect", defaultValue: false)
    /// Whether a plain click on a printed image path whose file exists opens the image viewer, also while the program
    /// reports the mouse, and hovering it underlines it (on by default, Supervisor decision 2026-12-01, IMAGECLICK);
    /// off: only ⌘-click opens it (G11). Read at each press and hover, so open tabs follow.
    static let terminalOpensImagePathsOnClick = SettingsKey<Bool>(
        name: "terminal.opensImagePathsOnClick",
        defaultValue: true
    )
    /// The same for a printed path of an existing folder, which opens in Finder (FOLDERLINK).
    static let terminalOpensFolderPathsOnClick = SettingsKey<Bool>(
        name: "terminal.opensFolderPathsOnClick",
        defaultValue: true
    )
    /// Whether Kite turns on macOS Secure Event Input while the focused terminal is at a password prompt (FR-TERM-88;
    /// on
    /// by default, Supervisor decision 2026-11-21, KX-SKE). Read at each check, so open tabs follow.
    static let terminalSecureInputAtPasswordPrompts = SettingsKey<Bool>(
        name: "terminal.secureInputAtPasswordPrompts",
        defaultValue: true
    )
    /// Whether ⌘V with only an image on the pasteboard sends ⌃V to Claude Code or Codex in the tab's foreground (they
    /// read the image themselves) and shows a short hint elsewhere (on by default, Supervisor decision 2026-11-15, step
    /// 50 A8); off: such a paste does nothing. Read at each paste, so open tabs follow.
    static let terminalPastesImagesIntoAgents = SettingsKey<Bool>(
        name: "terminal.pastesImagesIntoAgents",
        defaultValue: true
    )
    /// Whether a terminal tab the user cannot see (or any tab while Kite is inactive) posts a macOS notification when
    /// it rings the bell, sends OSC 9 / 777 or ends a long command (Settings → Shell; off by default, Supervisor
    /// decision 2026-11-14). Turning it on asks macOS for permission once. Read at each trigger.
    static let terminalNotifiesInBackground = SettingsKey<Bool>(
        name: "terminal.notifiesInBackground",
        defaultValue: false
    )
    /// How long a command at an integrated shell's prompt must run, in seconds, for its end to notify (Settings →
    /// Shell). Clamped to `Limits.terminalLongCommandSecondsRange` when read.
    static let terminalLongCommandSeconds = SettingsKey<Int>(
        name: "terminal.longCommandSeconds",
        defaultValue: Limits.terminalLongCommandDefaultSeconds
    )
    /// Where ⌘T and "+" start a new tab's shell: the project root (default) or the selected tab's current folder.
    /// Read at each new tab.
    static let terminalNewTabFolder = SettingsKey<TerminalNewTabFolder>(
        name: "terminal.newTabFolder",
        defaultValue: .projectFolder
    )
    /// The terminal cursor's shape (Settings → Terminal → Cursor); a program's DECSCUSR wins until it
    /// resets. Applied to open tabs at once.
    static let terminalCursorShape = SettingsKey<TerminalCursorShape>(
        name: "terminal.cursorShape",
        defaultValue: TerminalCursorSetting.default.shape
    )
    /// Whether the terminal cursor blinks (on by default; never with Reduce Motion or without focus). Applied to
    /// open tabs at once.
    static let terminalCursorBlinks = SettingsKey<Bool>(
        name: "terminal.cursorBlinks",
        defaultValue: TerminalCursorSetting.default.blinks
    )
    /// The Custom agent's command (Settings → General → AI agents, step 50 A2): the line New AI Session types at the
    /// shell's first prompt when Custom starts, stored as the raw text of the field; an empty value means the default
    /// command, which `AISessionCommand` alone defines. Custom counts as set only while the value says something other
    /// than that default (`AIAgentChoice.isCustomCommandSet`), so a value stored before step 50 keeps starting.
    static let aiSessionCommand = SettingsKey<String>(
        name: "terminal.aiSessionCommand",
        defaultValue: AISessionCommand.defaultCommand
    )
    /// The agent the sparkle starts until the user picks another from its menu (Settings → General). `nil` (never
    /// chosen): Claude Code, or Custom when a custom command is set (`AIAgentSelection`).
    static let aiDefaultAgent = SettingsKey<AIAgentChoice?>(name: "terminal.aiDefaultAgent", defaultValue: nil)
    /// The agent last picked from the sparkle's menu; the sparkle and the New AI Session shortcut start it. `nil`: the
    /// default agent. Cleared when the default changes in Settings, so the sparkle follows the new default.
    static let aiLastUsedAgent = SettingsKey<AIAgentChoice?>(name: "terminal.aiLastUsedAgent", defaultValue: nil)
    /// Whether New AI Session names a Claude Code session after the project folder (`claude --name <folder>`, step 52,
    /// Settings → General → AI agents; on by default), so the coordinator finds each project's Supervisor. Off: plain
    /// `claude`. Claude Code only: Codex and Custom never get a name. Read at each start.
    static let aiNamesClaudeSessions = SettingsKey<Bool>(name: "terminal.aiNamesClaudeSessions", defaultValue: true)
    /// The coordinator hub's folder (Window → Coordinator, step 52), as a file path; empty (the default): not chosen
    /// yet, so the next launch asks for it (Settings → General → AI agents shows, chooses and clears it).
    static let aiCoordinatorFolder = SettingsKey<String>(name: "terminal.aiCoordinatorFolder", defaultValue: "")
    /// Whether the AI sessions that ran when Kite relaunched into an update start again in their restored tabs
    /// (AUTORESUME, Settings → General → AI agents; on by default). Off: those tabs only offer Resume (G4).
    static let resumesAgentsAfterUpdate = SettingsKey<Bool>(
        name: "terminal.resumesAgentsAfterUpdate", defaultValue: true
    )
    /// The one-shot "relaunched after an update" marker (`UpdateRelaunchMarker`): written by the update relaunch,
    /// removed by the next launch (`UpdateRelaunchResumes`). `nil`: none.
    static let updateRelaunchMarker = SettingsKey<UpdateRelaunchMarker?>(
        name: "updates.relaunchMarker", defaultValue: nil
    )
    /// Whether the coordinator was started from its introduction once (HUBINTRO): until then Window → Coordinator, its
    /// shortcut and the rail's tile show what it is and what Start does first (`CoordinatorIntroViewModel`).
    static let coordinatorIntroduced = SettingsKey<Bool>(name: "coordinator.hasIntroduced", defaultValue: false)
    /// The Terms & Conditions version the user accepted (TERMS); 0 (the default): none yet. Lower than
    /// `TermsVersion.current` shows the terms dialog at launch before any project window (`TermsViewModel`).
    static let acceptedTermsVersion = SettingsKey<Int>(name: "terms.acceptedVersion", defaultValue: 0)
    /// The hub folders (canonical, as `Project.url`) whose window hides the Coordinator dashboard (HUBV2): added on
    /// hide, removed on show; shown by default.
    static let coordinatorDashboardHiddenHubs = SettingsKey<[URL]>(
        name: "coordinator.dashboardHidden",
        defaultValue: []
    )
    /// The Coordinator dashboard's width after the user dragged it (HUBV2).
    static let coordinatorDashboardWidth = SettingsKey<Double>(
        name: "coordinator.dashboardWidth", defaultValue: Layout.hubDashboardDefaultWidth
    )
    /// Whether the hub window's "Try: …" hint was dismissed (HUBINTRO): then it is never shown again.
    static let coordinatorHubHintDismissed = SettingsKey<Bool>(
        name: "coordinator.hubHintDismissed", defaultValue: false
    )
    /// Whether a project's terminal tabs come back when it opens again (Settings → General; on by default). Off: one
    /// fresh tab in the project root, and nothing is remembered (FR-TERM-18).
    static let restoresTerminalTabs = SettingsKey<Bool>(name: "terminal.restoresTabs", defaultValue: true)
    /// Whether a restored terminal tab also shows the output it had (Settings → General; on by default, only in effect
    /// while `restoresTerminalTabs` is on, FR-TERM-25). Off stops saving output; files already saved stay until read
    /// or until their tab closes.
    static let terminalRestoresScrollback = SettingsKey<Bool>(name: "terminal.restoresScrollback", defaultValue: true)
    /// Whether new terminal tabs start zsh with Kite's shell integration (Settings → General; on by default,
    /// FR-TERM-19). Read at each new tab; running tabs keep what they started with.
    static let terminalShellIntegration = SettingsKey<Bool>(name: "terminal.shellIntegration", defaultValue: true)
    /// Whether the commands run in a project's terminals are remembered (Settings → General → Remember terminal
    /// commands; on by default, FR-TERM-20). Off stops recording and keeps what is saved (plan 49 §7.2).
    static let terminalCommandHistory = SettingsKey<Bool>(name: "terminal.commandHistory", defaultValue: true)
    /// The terminal tabs open per project (custom names and folders in strip order, selected tab), most recently
    /// written project first; at most `Limits.maxRememberedTerminalTabProjects` projects. Restored when the project
    /// opens, as fresh shells (FR-TERM-18).
    static let terminalOpenTabs = SettingsKey<[TerminalTabsRecord]>(name: "terminal.openTabs", defaultValue: [])
    /// Whether the project rail is expanded (212 pt, names and status) instead of collapsed (52 pt avatars). App-wide:
    /// every project window follows it. Default collapsed (user decision 2026-11-03).
    static let projectRailIsExpanded = SettingsKey<Bool>(name: "projectRail.isExpanded", defaultValue: false)
    /// The avatar colours picked in the rail's Color ▸ menu, by canonical project path (none: the hash colour).
    static let projectRailAvatarColors = SettingsKey<ProjectRailColorOverrides>(
        name: "projectRail.avatarColors",
        defaultValue: ProjectRailColorOverrides()
    )
    /// Whether the rail, the project switcher and the recents show a project's own app icon (found in its folder) in
    /// place of its initials (Settings > General). On by default (ADR 2026-11-30 project-rail-shows-the-project-icon).
    static let projectRailShowsProjectIcons = SettingsKey<Bool>(
        name: "projectRail.showsProjectIcons",
        defaultValue: true
    )
    /// Whether the editor draws faint marks for spaces and tabs (View > Show Whitespace, Settings > Editor). App-wide.
    static let editorShowsWhitespace = SettingsKey<Bool>(name: "editor.showsWhitespace", defaultValue: false)
    /// Whether typing an opening bracket or quote inserts its closer (Settings > Editor).
    static let editorAutoClosesBrackets = SettingsKey<Bool>(name: "editor.autoClosesBrackets", defaultValue: true)
    /// Whether a save removes trailing spaces and tabs from every line first (Settings > Editor). Off by default.
    static let editorTrimsTrailingWhitespaceOnSave = SettingsKey<Bool>(
        name: "editor.trimsTrailingWhitespaceOnSave",
        defaultValue: false
    )
    /// Whether a save ends the text with a line break first, when it has none (Settings > Editor). Off by default.
    static let editorEnsuresFinalNewlineOnSave = SettingsKey<Bool>(
        name: "editor.ensuresFinalNewlineOnSave",
        defaultValue: false
    )
    /// The projects (canonical folder URLs, as `Project.url`) whose window has the terminal maximized: added on
    /// maximize, removed on restore; a window opening one of them opens maximized (`ToolWindowsViewModel+Maximize`).
    static let terminalMaximizedProjects = SettingsKey<[URL]>(name: "toolWindows.terminalMaximized", defaultValue: [])
    /// The projects whose window has the editor area maximized (its terminal tab alone, `+EditorMaximize`): a window
    /// opening one of them maximizes it again once its restored editor-area terminals are in the strip.
    static let editorMaximizedProjects = SettingsKey<[URL]>(name: "toolWindows.editorMaximized", defaultValue: [])
    /// Where an opened project goes (Settings → General → Open projects in): the current project window (default,
    /// user decision 2026-11-11) or a window of its own.
    static let projectOpenTarget = SettingsKey<ProjectOpenTarget>(
        name: "projects.openTarget",
        defaultValue: .currentWindow
    )
    /// The open project windows, each with its projects and its active one; their windows are reopened on launch.
    /// `nil` until first written: launch then migrates `openProjects` into one window (`ProjectWindowRecord.migrated`).
    static let projectWindows = SettingsKey<[ProjectWindowRecord]?>(name: "projects.windows", defaultValue: nil)
    /// Whether the updater checks the release feed on its own schedule (Settings → General → Check for updates
    /// automatically; on by default). Applied to Sparkle at launch and on every change (`UpdatesViewModel`).
    static let checksForUpdatesAutomatically = SettingsKey<Bool>(
        name: "updates.checksAutomatically",
        defaultValue: true
    )
    /// Whether Kite shows its AI sessions icon in the menu bar (Settings → General, step 51; on by default).
    static let menuBarShowsSessions = SettingsKey<Bool>(name: "menuBar.showsSessions", defaultValue: true)
    /// Whether the account usage stands beside the menu bar icon (Settings → General; on by default). The panel shows
    /// it either way.
    static let menuBarShowsUsage = SettingsKey<Bool>(name: "menuBar.showsUsage", defaultValue: true)
    /// Claude Code's config folder chosen by the user (the Chat view's Choose Folder…, CHATVIEW design §2), as an
    /// absolute file path: tried first when a Claude Code tab's session files are looked for, before the process's own
    /// `CLAUDE_CONFIG_DIR`, Kite's login-shell value and `~/.claude`. `nil` (the default): none chosen.
    static let claudeConfigFolderOverride = SettingsKey<String?>(
        name: "chat.claudeConfigFolderOverride",
        defaultValue: nil
    )
    /// Where a tab's Chat shows (Settings → General → AI agents, CHATVIEW): beside the terminal (the default) or in
    /// place of it. Read by every window at once.
    static let chatLayout = SettingsKey<ChatLayout>(name: "chat.layout", defaultValue: .besideTerminal)
    /// Repositories the user trusted in the trust step (`RepositoryTrustViewModel`): git common folder → fingerprint of
    /// the code it runs (`RepositoryCodeReport.fingerprint`). A changed list asks again.
    static let trustedRepositories = SettingsKey<[String: String]>(name: "git.trustedRepositories", defaultValue: [:])
}

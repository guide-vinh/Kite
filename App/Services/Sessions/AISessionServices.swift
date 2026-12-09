import CoreKit
import Foundation

/// What New AI Session needs from the outside (`TerminalTabsViewModel+AISession`), built by the composition root.
struct AISessionServices: Sendable {
    /// Whether the user's shell can run the command's first word.
    let toolLocator: any AIToolLocating
    /// Where the Settings value is read from, at each trigger.
    let settings: any SettingsStore
    /// Speaks the panel's notice to VoiceOver.
    let announcer: any ProjectRailAnnouncing
    /// The rail's open projects, read at each trigger: two projects whose folders share a name get distinct Claude Code
    /// session names (`ClaudeSessionName.base(project:among:)`, HUB-C).
    let openProjects: @MainActor @Sendable () -> [URL]
    /// The settings file Kite's own Claude Code lines start with (`+ClaudeLaunch`); `nil`: the plain lines.
    let claudeLaunch: (any ClaudeLaunchSettingsProviding)?

    init(
        toolLocator: any AIToolLocating,
        settings: any SettingsStore,
        announcer: any ProjectRailAnnouncing,
        openProjects: @escaping @MainActor @Sendable () -> [URL] = { [] },
        claudeLaunch: (any ClaudeLaunchSettingsProviding)? = nil
    ) {
        self.toolLocator = toolLocator
        self.settings = settings
        self.announcer = announcer
        self.openProjects = openProjects
        self.claudeLaunch = claudeLaunch
    }
}

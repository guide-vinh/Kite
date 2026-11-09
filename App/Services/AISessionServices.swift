import CoreKit

/// What New AI Session needs from the outside (`TerminalTabsViewModel+AISession`), built by the composition root.
struct AISessionServices: Sendable {
    /// Whether the user's shell can run the command's first word.
    let toolLocator: any AIToolLocating
    /// Where the Settings value is read from, at each trigger.
    let settings: any SettingsStore
    /// Speaks the panel's notice to VoiceOver.
    let announcer: any ProjectRailAnnouncing
}

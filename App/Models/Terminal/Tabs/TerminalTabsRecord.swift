import Foundation

/// The terminal tabs remembered for one project (`AppSettings.terminalOpenTabs`): the tabs in strip order and which
/// one was selected. Versioned: a record of a `version` outside `readableVersions` is not restored (a later format may
/// change the fields).
struct TerminalTabsRecord: Codable, Sendable, Equatable {
    /// The format written by this build: 2 added `TerminalTabRecord.scrollbackID` (FR-TERM-25), 3 added
    /// `TerminalTabRecord.claudeSessionName` (step 52), 4 `agentKind` and `agentSessionID` (G4).
    static let currentVersion = 4
    /// The formats this build restores: version 1 records decode with no saved output, versions 1 and 2 with no
    /// session name, versions 1 to 3 with no AI session to resume.
    static let readableVersions = 1 ... currentVersion

    let version: Int
    /// The project folder the tabs belong to (the key of the record).
    let project: URL
    let tabs: [TerminalTabRecord]
    /// Index into `tabs` of the selected tab; `nil` when none was selected.
    let selectedIndex: Int?
    /// Whether an editor tab (a file, a diff or an editor-area terminal) had the keyboard when the record was written
    /// (SPLITKEY, `TerminalLaunchKeyboard`); `nil` in a record written before it existed. Optional within version 4:
    /// an older build ignores the key.
    let editorHadKeyboard: Bool?

    init(
        project: URL, tabs: [TerminalTabRecord], selectedIndex: Int?, editorHadKeyboard: Bool? = nil,
        version: Int = Self.currentVersion
    ) {
        self.version = version
        self.project = project
        self.tabs = tabs
        self.selectedIndex = selectedIndex
        self.editorHadKeyboard = editorHadKeyboard
    }

    /// `records` with `record` stored for its project: moved to the front (most recently written first), other
    /// projects kept, and the oldest dropped beyond `limit`. A record without tabs only removes the project's entry.
    static func storing(_ record: Self, in records: [Self], limit: Int) -> [Self] {
        let others = records.filter { $0.project.standardizedFileURL != record.project.standardizedFileURL }
        let updated = record.tabs.isEmpty ? others : [record] + others
        return Array(updated.prefix(limit))
    }

    /// The ids of the saved outputs `records` point to.
    static func scrollbackIDs(in records: [Self]) -> Set<UUID> {
        Set(records.flatMap(\.tabs).compactMap(\.scrollbackID))
    }

    /// The record stored for `project`, if any.
    static func record(for project: URL, in records: [Self]) -> Self? {
        records.first { $0.project.standardizedFileURL == project.standardizedFileURL }
    }
}

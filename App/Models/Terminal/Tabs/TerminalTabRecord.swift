import CoreKit
import Foundation

/// One remembered terminal tab (`TerminalTabsRecord`): the name the user gave it, the folder its shell was in, when its
/// output was saved (FR-TERM-25) the id of that file, the Claude Code session name Kite started in it (step 52), and
/// the AI session that ran in it (G4), and whether it was in the editor area (TERMTAB). Never a command or a title: a
/// restored tab is a fresh shell (FR-TERM-18).
struct TerminalTabRecord: Codable, Sendable, Equatable {
    /// `TerminalTab.customName` (Rename Tab, FR-TERM-17); `nil`: the automatic title.
    let customName: String?
    /// The shell's last known folder, inside or outside the project; `nil`: the project root.
    let folder: URL?
    /// The saved output's file (`TerminalScrollbackStoring`), since record version 2; `nil`: none (and in every
    /// version 1 record, which has no such field).
    let scrollbackID: UUID?
    /// `TerminalTab.claudeSessionName` (a project's Supervisor, or the coordinator), since record version 3, so a
    /// restored hub tab is found again and Supervisor numbering goes on; `nil`: none (and in every older record).
    let claudeSessionName: String?
    /// The agent that ran in the tab (`TerminalAgentKind.rawValue`), since record version 4 (G4), so the restored tab
    /// offers Resume; `nil`: none (and in every older record). A kind this build does not know offers nothing.
    let agentKind: String?
    /// That agent's session id as its tool's files named it (`AgentSessionFacts.sessionID`), since record version 4;
    /// `nil`: unknown. Checked again before it is typed (`AgentResumeLine`).
    let agentSessionID: String?
    /// `true` when the tab was in the editor area (TERMTAB, 0.1.8); `nil` (never written `false`): the panel. Added
    /// within version 4: an older build ignores the key and restores the tab to the panel.
    let isInEditorArea: Bool?
    /// `true` when the tab was the editor area's active tab (LIVE018 fix), so the restore shows it again; `nil` (never
    /// written `false`): not active. Added within version 4 like `isInEditorArea`.
    let isEditorAreaActive: Bool?
    /// The tab's place in the editor strip, among its files and diffs (DRAGTABS), so the restore puts it back between
    /// the same files; `nil` (never written for a panel tab): after the files. Added within version 4 like
    /// `isInEditorArea`.
    let editorStripIndex: Int?
    /// `true` when the tab was in the editor area's secondary (right) pane (SPLIT); `nil` (never written `false`): the
    /// primary pane, or the panel. Added within version 4 like `isInEditorArea`: an older build ignores the key.
    let isInSecondaryPane: Bool?
    /// `true` when the tab was the one the editor pane without the keyboard showed (PANERESTORE), so the restore shows
    /// it there again; `nil` (never written `false`): not. Added within version 4 like `isInEditorArea`.
    let isEditorAreaOtherPaneShown: Bool?

    /// `true` when the tab was the project's coordinator tab without the coordinator's session name (HUBICON); `nil`
    /// (never written `false`): not. Added within version 4 like `isInEditorArea`.
    let isAdoptedCoordinator: Bool?

    /// `true` when the agent ran with `--remote-control` (RCRESUME, FR-TERM-108); `nil` (never written `false`): not,
    /// and in every older record. Added within version 4 like `isInEditorArea`: an older build ignores the key.
    let agentRemoteControl: Bool?
    /// The name given to `--remote-control`, when one was (RCRESUME); `nil`: none. Added within version 4.
    let agentRemoteControlName: String?
    /// The agent's `--add-dir` folders (RCRESUME); `nil` (never written empty): none. Added within version 4. Checked
    /// again before the resume types them (a folder that is gone is left out).
    let agentAdditionalDirectories: [URL]?

    init(
        customName: String?, folder: URL?, scrollbackID: UUID? = nil, claudeSessionName: String? = nil,
        agent: TerminalAgentResume? = nil, isInEditorArea: Bool = false,
        isEditorAreaActive: Bool = false, editorStripIndex: Int? = nil, isInSecondaryPane: Bool = false,
        isEditorAreaOtherPaneShown: Bool = false, isAdoptedCoordinator: Bool = false
    ) {
        self.customName = customName
        self.folder = folder
        self.scrollbackID = scrollbackID
        self.claudeSessionName = claudeSessionName
        agentKind = agent?.kind.rawValue
        agentSessionID = agent?.sessionID
        let launch = agent?.launch ?? .none
        agentRemoteControl = launch.remoteControl ? true : nil
        agentRemoteControlName = launch.remoteControlName
        agentAdditionalDirectories = launch.additionalDirectories.isEmpty ? nil : launch.additionalDirectories
        self.isInEditorArea = isInEditorArea ? true : nil
        self.isEditorAreaActive = isInEditorArea && isEditorAreaActive ? true : nil
        self.editorStripIndex = isInEditorArea ? editorStripIndex : nil
        self.isInSecondaryPane = isInEditorArea && isInSecondaryPane ? true : nil
        self.isEditorAreaOtherPaneShown = isInEditorArea && isEditorAreaOtherPaneShown ? true : nil
        self.isAdoptedCoordinator = isAdoptedCoordinator ? true : nil
    }

    /// The AI session the restored tab offers to resume; `nil` when none ran or its kind is unknown.
    var agent: TerminalAgentResume? {
        let launch = AgentLaunchOptions(
            remoteControl: agentRemoteControl ?? false, remoteControlName: agentRemoteControlName,
            additionalDirectories: agentAdditionalDirectories ?? []
        )
        return TerminalAgentResume(recordKind: agentKind, sessionID: agentSessionID, launch: launch)
    }
}

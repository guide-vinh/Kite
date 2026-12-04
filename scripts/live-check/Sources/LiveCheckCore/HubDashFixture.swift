import Foundation

/// HUB.dash (HUBV2): the invented hub and projects the Coordinator dashboard check opens, the copy's preferences it
/// seeds, and the English texts it looks for (App: HubDashboard.xcstrings, `CoordinatorHub`, `AppSettings`). Pure
/// (`HubDashTests`). Neutral names only.
public enum HubDashFixture {
    /// The fixture folder under the harness's fixtures (removed and written again by every run of the check).
    public static let folder = "hub-dash"
    /// The hub's folder name (its rail tile and window title).
    public static let hubName = "Hub"
    /// The projects `projects.md` lists, in order: a decision card (`alder`) and two Supervisor rows.
    public static let projects = ["alder", "birch", "cedar"]
    public static let decisionProject = "alder"
    public static let decision = "Merge the parser port now?"
    /// The coordinator's Claude Code session name (`CoordinatorHub.sessionName`): the stub's cue file name too.
    public static let coordinatorSession = "agent-tong"

    // MARK: Copy preferences (`AppSettings`)

    public static let coordinatorFolderKey = "terminal.aiCoordinatorFolder"
    public static let hiddenHubsKey = "coordinator.dashboardHidden"
    public static let openTabsKey = "terminal.openTabs"
    /// Every key the check writes; all are deleted again at its end.
    public static let seededKeys = [coordinatorFolderKey, hiddenHubsKey, openTabsKey]

    // MARK: Texts in the copy

    public static let answerButton = "Answer in Coordinator"
    public static let decisionsSection = "Waiting for you"
    public static let supervisorsSection = "Supervisors"
    public static let hideButton = "Hide"
    public static let stripButton = "Show the dashboard over the terminal"
    /// What the typed draft must hold (`hubDashboard.answerDraft`: About %1$@'s decision “%2$@”: ).
    public static var draftParts: [String] {
        ["About \(decisionProject)'s decision", decision]
    }

    /// Whether the stub's echo of the draft in `text` holds every part. The echo is one long line that the narrow
    /// coordinator tab soft-wraps (each visual line its own line in the AX text, the blank at a wrap possibly
    /// dropped), so blanks and line breaks are ignored on both sides.
    public static func showsDraft(in text: String) -> Bool {
        draftParts.allSatisfy { contains(text, ignoringWraps: $0) }
    }

    /// Whether `text` holds `part` once blanks and line breaks are ignored on both sides (soft wraps, the stub's
    /// banner too).
    public static func contains(_ text: String, ignoringWraps part: String) -> Bool {
        squeezed(text).contains(squeezed(part))
    }

    private static func squeezed(_ text: String) -> String {
        String(text.unicodeScalars.filter { !CharacterSet.whitespacesAndNewlines.contains($0) }.map(Character.init))
    }

    // MARK: Files

    /// Relative path → text of every file under `folder`.
    public static func files() -> [String: String] {
        var files = [
            "\(hubName)/.claude/skills/\(coordinatorSession)/SKILL.md": "# Fixture hub marker (live check HUB.dash)\n",
            "\(hubName)/CLAUDE.md": "# Fixture hub (live check HUB.dash)\n",
            "\(hubName)/projects.md": projectsText,
            "\(hubName)/ledger.md": ledgerText,
        ]
        for (name, status) in zip(projects, statuses) {
            files["\(name)/docs/slp/STATUS.md"] = "# \(name) status\n\n" + status
        }
        return files
    }

    static let projectsText = """
    # Projects

    | project | session name | path | agent |
    |---|---|---|---|
    | alder | alder-sup | ../alder | claude |
    | birch | | ../birch | |
    | cedar | cedar-sup | ../cedar | |

    """

    static let ledgerText = """
    # Ledger

    | project | task | status | last report | decisions waiting |
    |---|---|---|---|---|
    | alder | T-1 Parser port | running | tests green | \(decision) |
    | birch | T-2 Docs pass | queued | | none |
    | cedar | T-3 CSV export | running | half done | none |

    """

    static let statuses = [
        "- State: waiting-PO\n- Doing: parser port review\n- Branch: parser-port\n",
        "- State: idle\n- Doing: none\n- Branch: main\n",
        "- State: blocked\n- Doing: CSV export, waiting on a fixture\n- Branch: csv-export\n",
    ]

    // MARK: Seeded values (JSON, as Kite's `UserDefaultsSettingsStore` keeps them)

    /// `[TerminalTabsRecord]`: the hub with one tab tagged as the coordinator's, selected, so a launch from the
    /// dashboard types the coordinator's line in that tab's shell (where the check put the stub first on PATH).
    public static func openTabsJSON(hub: URL) throws -> Data {
        let record = TabsRecord(
            version: 4, project: hub, tabs: [TabRecord(claudeSessionName: coordinatorSession)], selectedIndex: 0
        )
        return try JSONEncoder().encode([record])
    }

    /// The coordinator's folder as the copy's settings store keeps every value: JSON-encoded `Data` (a JSON string). A
    /// plain `defaults` string does not decode, and the copy then had no hub (live0110 fix run: "not the hub's
    /// window").
    public static func coordinatorFolderJSON(hub: URL) throws -> Data {
        try JSONEncoder().encode(hub.path)
    }

    /// `[URL]`: the dashboard starts hidden in the hub, so the check's ⌃⌥⌘D shows it.
    public static func hiddenHubsJSON(hub: URL) throws -> Data {
        try JSONEncoder().encode([hub])
    }

    private struct TabsRecord: Encodable {
        let version: Int
        let project: URL
        let tabs: [TabRecord]
        let selectedIndex: Int
    }

    private struct TabRecord: Encodable {
        let claudeSessionName: String
    }
}

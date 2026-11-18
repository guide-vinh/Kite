import Foundation

/// One file of the coordinator hub's template (step 52): shipped flat in the app's `HubTemplate` resource folder and
/// written to its place in the hub folder on first use (`HubTemplateWriting`). Pure mapping (`HubTemplateFileTests`).
enum HubTemplateFile: CaseIterable, Sendable {
    case instructions
    case skill
    case claudeSettings
    case projects
    case ledger
    case readme

    /// The order setup writes the files: `CLAUDE.md` last, because its presence means "set up" (`needsSetup`).
    static var writeOrder: [Self] {
        allCases.filter { $0 != .instructions } + [.instructions]
    }

    /// The bundle's folder of the template files.
    static let resourceFolder = "HubTemplate"

    /// The file's name in `resourceFolder`.
    var resourceName: String {
        switch self {
        case .instructions: CoordinatorHub.instructionsFileName
        case .skill: "SKILL.md"
        case .claudeSettings: "settings.json"
        case .projects: "projects.md"
        case .ledger: "ledger.md"
        case .readme: "README.md"
        }
    }

    /// Where the file goes, relative to the hub folder.
    var destinationPath: String {
        switch self {
        case .instructions: CoordinatorHub.instructionsFileName
        case .skill: ".claude/skills/\(CoordinatorHub.sessionName)/SKILL.md"
        case .claudeSettings: ".claude/settings.json"
        case .projects: "projects.md"
        case .ledger: "ledger.md"
        case .readme: "README.md"
        }
    }

    /// `destinationPath` under `hub`.
    func destination(in hub: URL) -> URL {
        hub.appending(path: destinationPath, directoryHint: .notDirectory)
    }
}

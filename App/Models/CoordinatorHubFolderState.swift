import Foundation

/// Whether a folder may be the coordinator's hub (step 52 follow-up): decided from what the folder holds, before Kite
/// writes into it, stores it or starts the coordinator there. Pure (`CoordinatorHubFolderStateTests`); the facts come
/// from `CoordinatorHubFolderInspecting`.
enum CoordinatorHubFolderState: Equatable, Sendable {
    /// It has the hub template's marker, the coordinator skill (`HubTemplateFile.skill`).
    case hub
    /// No marker and no `CLAUDE.md`: setup may write the template there (after the user confirms).
    case emptyCanBecomeHub
    /// Its own `CLAUDE.md` but no marker: an ordinary project. Never written to, stored or started in.
    case projectNotHub
    /// Not a folder (gone, or a file): opening it reports the error.
    case missing

    /// What a folder holds, as far as the decision needs.
    struct Facts: Equatable, Sendable {
        var isFolder: Bool
        var hasHubMarker: Bool
        var hasInstructions: Bool
    }

    /// The file whose presence makes a folder the hub, relative to it.
    static var markerPath: String {
        HubTemplateFile.skill.destinationPath
    }

    init(_ facts: Facts) {
        if !facts.isFolder {
            self = .missing
        } else if facts.hasHubMarker {
            self = .hub
        } else if facts.hasInstructions {
            self = .projectNotHub
        } else {
            self = .emptyCanBecomeHub
        }
    }
}

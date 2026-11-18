import Foundation

/// Why the coordinator hub's template could not be written (`HubTemplateWriting`, step 52).
enum HubTemplateError: Error, LocalizedError, Equatable {
    /// The app bundle lacks the template file `name` (a broken install).
    case resourceMissing(name: String)
    /// Writing `path` (or making its folder) failed.
    case writeFailed(path: String)

    var errorDescription: String? {
        switch self {
        case let .resourceMissing(name):
            String(
                localized: "error.coordinator.resourceMissing",
                defaultValue: "Kite could not find its coordinator template file “\(name)”."
            )
        case let .writeFailed(path):
            String(
                localized: "error.coordinator.writeFailed",
                defaultValue: "Kite could not write “\((path as NSString).abbreviatingWithTildeInPath)”."
            )
        }
    }
}

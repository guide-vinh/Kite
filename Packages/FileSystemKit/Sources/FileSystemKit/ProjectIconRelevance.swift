import CoreKit
import Foundation

/// Whether a file event may have changed a project's icon (`ProjectIconLocations`). The watcher names folders, not
/// files, so a folder counts when an icon place is in it or a catalog could appear in it: the root and the folders
/// less than `catalogSearchDepth` below it (every web, logo and `.icns` place, a new `*.xcassets`), and anything
/// inside a catalog, an icon set or the Android resources. Pure.
struct ProjectIconRelevance: Sendable {
    let catalogSearchDepth: Int

    func mayChangeIcon(_ event: FileChangeEvent, root: URL) -> Bool {
        if event.requiresRescan {
            return true
        }
        let rootComponents = root.standardizedFileURL.pathComponents
        return event.directories.contains { directory in
            let components = directory.standardizedFileURL.pathComponents
            guard components.starts(with: rootComponents) else {
                return false
            }
            return isRelevant(Array(components.dropFirst(rootComponents.count)))
        }
    }

    /// `relative`: the folder's path components below the root (empty for the root).
    func isRelevant(_ relative: [String]) -> Bool {
        if relative.count < catalogSearchDepth {
            return true
        }
        let android = ProjectIconLocations.androidResources.split(separator: "/").map(String.init)
        if relative.starts(with: android) {
            return true
        }
        let bundleExtensions = [ProjectIconLocations.catalogExtension, ProjectIconLocations.appIconSetExtension]
        return relative.contains { bundleExtensions.contains(URL(filePath: $0).pathExtension) }
    }
}

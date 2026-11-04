import AppKit
import UniformTypeIdentifiers

/// What a dragged rail tile carries: a private type named after the app's bundle identifier
/// (`<bundle id>.project-rail-tile`, no Info.plist declaration) holding the project's canonical path, visible to this
/// process only. The rail accepts drops of this type alone, so files or text dropped on it do nothing, and other apps
/// never see the item.
enum ProjectRailDragItem {
    /// The type identifier's suffix after the bundle identifier.
    private static let typeSuffix = "project-rail-tile"

    /// The private drag type of `bundle`'s app (the process name when it has no identifier, e.g. a bare test host).
    static func type(bundle: Bundle = .main) -> UTType {
        let prefix = bundle.bundleIdentifier ?? ProcessInfo.processInfo.processName
        return UTType(importedAs: "\(prefix).\(typeSuffix)")
    }

    /// The item provider of a drag of the project at `url`.
    static func provider(for url: URL, bundle: Bundle = .main) -> NSItemProvider {
        let data = Data(ProjectAvatarColor.pathKey(of: url).utf8)
        let provider = NSItemProvider()
        let identifier = type(bundle: bundle).identifier
        provider.registerDataRepresentation(forTypeIdentifier: identifier, visibility: .ownProcess) { completion in
            completion(data, nil)
            return nil
        }
        return provider
    }
}

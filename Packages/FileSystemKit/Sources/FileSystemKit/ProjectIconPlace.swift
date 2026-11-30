/// One kind of place where a project keeps its app icon (`ProjectIconLocations`). Paths are relative to the project
/// root, `/`-separated; `""` is the root itself.
enum ProjectIconPlace: Sendable, Equatable {
    /// The `AppIcon.appiconset` (else the first other `*.appiconset`) of the shallowest `*.xcassets` catalog in the
    /// folders down to `FileSystemLimits.projectIconCatalogSearchDepth`: the image its `Contents.json` lists that is
    /// the smallest one large enough, then the others, largest first.
    case assetCatalog
    /// Files ending in `.<fileExtension>` in the root, then in its folders down to `maxDepth` levels (by name).
    case fileExtension(String, maxDepth: Int)
    /// For each folder in order, each name in order.
    case files(names: [String], folders: [String])
    /// `name` in each `<parent>/<folderPrefix>*` folder, the densest first (`densityOrder`, then by name).
    case densityFolders(parent: String, folderPrefix: String, name: String, densityOrder: [String])
}

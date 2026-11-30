/// Where the project icon search looks, in order: the first place holding an icon that decodes wins
/// (ADR 2026-11-30 project-rail-shows-the-project-icon). A fixed, bounded list: nothing else in the tree is read.
enum ProjectIconLocations {
    /// The catalog's icon set Xcode names by default; any other `*.appiconset` comes after it.
    static let appIconSetName = "AppIcon.appiconset"
    static let appIconSetExtension = "appiconset"
    static let catalogExtension = "xcassets"
    static let catalogContentsName = "Contents.json"

    /// The web places: the file names, the largest kinds first (a 180 px touch icon, then vector, then bitmaps, the
    /// `.ico` last), in the folders web frameworks serve from (Next.js `app/` and `src/app/`).
    static let webNames = [
        "apple-touch-icon.png", "icon.svg", "favicon.svg", "icon.png", "favicon.png", "favicon.ico",
    ]
    static let webFolders = ["", "public", "static", "app", "src/app"]

    /// Android launcher icons (also Flutter's and React Native's `android/` folder).
    static let androidResources = "android/app/src/main/res"
    static let androidFolderPrefix = "mipmap-"
    static let androidIconName = "ic_launcher.png"
    static let androidDensities = ["xxxhdpi", "xxhdpi", "xhdpi", "hdpi", "mdpi", "ldpi"]

    /// The last resort: an icon or logo at the root or in `assets/` (Expo and Electron keep `assets/icon.png`).
    static let logoNames = ["icon.png", "logo.svg", "logo.png"]
    static let logoFolders = ["", "assets"]

    /// Folders never searched for a catalog or an `.icns` (dependencies and build output: large, and never the
    /// project's own icon). Hidden folders are skipped too.
    static let skippedFolderNames: Set<String> = [
        "node_modules", "Pods", "Carthage", "DerivedData", "build", "dist", "out", "target", "vendor",
    ]
    /// The `.icns` search one level down still looks in `build/`: electron-builder keeps the app's `icon.icns` there.
    static let icnsSkippedFolderNames = skippedFolderNames.subtracting(["build"])
    /// Bundle-like folders never searched inside (an app, a project file, a catalog other than the one found).
    static let skippedFolderExtensions: Set<String> = [
        "app", "appex", "bundle", "framework", "xcframework", "xcodeproj", "xcworkspace", "xcassets", "playground",
        "icon",
    ]

    /// The search order.
    static let standard: [ProjectIconPlace] = [
        .assetCatalog,
        .fileExtension("icns", maxDepth: 1),
        .files(names: webNames, folders: webFolders),
        .densityFolders(
            parent: androidResources, folderPrefix: androidFolderPrefix, name: androidIconName,
            densityOrder: androidDensities
        ),
        .files(names: logoNames, folders: logoFolders),
    ]
}

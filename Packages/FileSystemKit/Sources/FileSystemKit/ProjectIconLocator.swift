import Foundation

/// Lists the files that may hold a project's icon, place by place in `places`' order (`ProjectIconLocations`). Only
/// the listed places are looked at: at most `FileSystemLimits.projectIconMaxFoldersListed` folders are listed, never
/// deeper than each place allows, never through a symbolic link to a folder. A file whose real path (symbolic links
/// resolved) leads outside the root, or that is not a regular file, is left out. Reads folder listings and the
/// catalogs' `Contents.json` only, never the images.
struct ProjectIconLocator: Sendable {
    var places: [ProjectIconPlace] = ProjectIconLocations.standard
    var maxFoldersListed = FileSystemLimits.projectIconMaxFoldersListed
    var catalogSearchDepth = FileSystemLimits.projectIconCatalogSearchDepth

    /// The first non-`nil` result of `body` over the candidates, in order; places after it are not searched.
    func first<Result>(in root: URL, pixelSize: Int, _ body: (URL) -> Result?) -> Result? {
        guard let rootComponents = Self.realComponents(of: root) else {
            return nil
        }
        var budget = ProjectIconListingBudget(remaining: maxFoldersListed)
        for place in places {
            for url in files(at: place, root: root, pixelSize: pixelSize, budget: &budget)
                where Self.isContained(url, in: rootComponents)
            {
                if let result = body(url) {
                    return result
                }
            }
        }
        return nil
    }

    /// Every candidate, in order (tests and diagnostics).
    func candidates(in root: URL, pixelSize: Int) -> [URL] {
        var all: [URL] = []
        let none: URL? = first(in: root, pixelSize: pixelSize) { url in
            all.append(url)
            return nil
        }
        assert(none == nil, "the collecting body never returns a result")
        return all
    }

    // MARK: Places

    private func files(
        at place: ProjectIconPlace, root: URL, pixelSize: Int, budget: inout ProjectIconListingBudget
    ) -> [URL] {
        switch place {
        case .assetCatalog:
            catalogFiles(root: root, pixelSize: pixelSize, budget: &budget)
        case let .fileExtension(fileExtension, maxDepth):
            extensionFiles(fileExtension, maxDepth: maxDepth, root: root, budget: &budget)
        case let .files(names, folders):
            folders.flatMap { folder in
                names.map { Self.url(root, folder, $0) }
            }
        case let .densityFolders(parent, prefix, name, order):
            densityFiles(parent: Self.url(root, parent), prefix: prefix, name: name, order: order)
        }
    }

    /// The icon set of the shallowest catalog that has one, breadth first.
    private func catalogFiles(root: URL, pixelSize: Int, budget: inout ProjectIconListingBudget) -> [URL] {
        var level = [root]
        for _ in 0 ..< catalogSearchDepth {
            var next: [URL] = []
            for folder in level {
                guard let entries = budget.list(folder) else {
                    return []
                }
                for catalog in entries where catalog.isFolder
                    && catalog.url.pathExtension == ProjectIconLocations.catalogExtension
                {
                    let files = iconSetFiles(in: catalog.url, pixelSize: pixelSize)
                    if !files.isEmpty {
                        return files
                    }
                }
                next += entries.filter { $0.isSearchable(skipping: ProjectIconLocations.skippedFolderNames) }
                    .map(\.url)
            }
            level = next
        }
        return []
    }

    /// `AppIcon.appiconset` (else the first other icon set) of `catalog`: the files its `Contents.json` lists.
    private func iconSetFiles(in catalog: URL, pixelSize: Int) -> [URL] {
        let sets = ProjectIconFolderEntry.entries(of: catalog)
            .filter { $0.isFolder && $0.url.pathExtension == ProjectIconLocations.appIconSetExtension }
        let preferred = sets.first { $0.name == ProjectIconLocations.appIconSetName } ?? sets.first
        guard let set = preferred?.url,
              let data = Self.smallFile(set.appending(path: ProjectIconLocations.catalogContentsName)),
              let contents = AppIconSetContents(data: data)
        else {
            return []
        }
        return contents.candidates(forPixelSize: pixelSize).map { set.appending(path: $0) }
    }

    /// Files ending in `.<fileExtension>`: the root's, then each level's, down to `maxDepth`.
    private func extensionFiles(
        _ fileExtension: String, maxDepth: Int, root: URL, budget: inout ProjectIconListingBudget
    ) -> [URL] {
        var found: [URL] = []
        var level = [root]
        for depth in 0 ... maxDepth {
            var next: [URL] = []
            for folder in level {
                guard let entries = budget.list(folder) else {
                    return found
                }
                found += entries.filter { !$0.isFolder && $0.url.pathExtension == fileExtension }.map(\.url)
                if depth < maxDepth {
                    next += entries.filter { $0.isSearchable(skipping: ProjectIconLocations.icnsSkippedFolderNames) }
                        .map(\.url)
                }
            }
            level = next
        }
        return found
    }

    /// `name` in each `<prefix>*` folder of `parent`, by `order` of the density in the folder's name, then by name.
    private func densityFiles(parent: URL, prefix: String, name: String, order: [String]) -> [URL] {
        let folders = ProjectIconFolderEntry.entries(of: parent).filter { $0.isFolder && $0.name.hasPrefix(prefix) }
        func rank(_ folder: ProjectIconFolderEntry) -> Int {
            let qualifiers = folder.name.dropFirst(prefix.count).split(separator: "-").map(String.init)
            return order.firstIndex { qualifiers.contains($0) } ?? order.count
        }
        return folders
            .sorted { (rank($0), $0.name) < (rank($1), $1.name) }
            .map { $0.url.appending(path: name) }
    }

    // MARK: Helpers

    private static func url(_ root: URL, _ components: String...) -> URL {
        components.filter { !$0.isEmpty }.reduce(root) { $0.appending(path: $1) }
    }

    /// The file's data when it is a regular file of at most `FileSystemLimits.projectIconContentsMaxBytes`.
    private static func smallFile(_ url: URL) -> Data? {
        guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, // No file: no icon set here.
              size <= FileSystemLimits.projectIconContentsMaxBytes
        else {
            return nil
        }
        return try? Data(contentsOf: url) // Unreadable: the search goes on with the next place.
    }

    /// Whether `url` is a regular file whose real path is inside the root's real path.
    static func isContained(_ url: URL, in rootComponents: [String]) -> Bool {
        guard let components = realComponents(of: url), components.count > rootComponents.count,
              components.starts(with: rootComponents)
        else {
            return false
        }
        let resolved = URL(filePath: "/" + components.dropFirst().joined(separator: "/"))
        let values = try? resolved.resourceValues(forKeys: [.isRegularFileKey]) // Gone meanwhile: not an icon.
        return values?.isRegularFile == true
    }

    /// The path components of `url` with every symbolic link resolved (`realpath(3)`); `nil` when it does not exist.
    static func realComponents(of url: URL) -> [String]? {
        guard let resolved = realpath(url.standardizedFileURL.path(percentEncoded: false), nil) else {
            return nil
        }
        defer { free(resolved) }
        return URL(filePath: String(cString: resolved)).pathComponents
    }
}

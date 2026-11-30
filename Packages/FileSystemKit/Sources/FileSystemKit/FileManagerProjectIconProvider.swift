import CoreKit
import Foundation

/// `ProjectIconProviding` over the local disk: `ProjectIconLocator` lists the candidates in order and
/// `ProjectIconDecoder` decodes the first one that is a usable image. Runs off the caller's actor (`@concurrent`).
public struct FileManagerProjectIconProvider: ProjectIconProviding {
    private let locator: ProjectIconLocator
    private let relevance: ProjectIconRelevance

    public init() {
        self.init(locator: ProjectIconLocator())
    }

    init(locator: ProjectIconLocator) {
        self.locator = locator
        relevance = ProjectIconRelevance(catalogSearchDepth: locator.catalogSearchDepth)
    }

    @concurrent
    public func icon(for root: URL, limits: ProjectIconLimits) async -> ProjectIcon? {
        let decoder = ProjectIconDecoder()
        let pixelSize = limits.pixelSize * FileSystemLimits.projectIconDecodeHeadroom
        return locator.first(in: root, pixelSize: pixelSize) { url in
            guard !Task.isCancelled else {
                return nil
            }
            return decoder.decode(url, limits: limits).map { ProjectIcon(image: $0, source: url) }
        }
    }

    public func mayChangeIcon(_ event: FileChangeEvent, root: URL) -> Bool {
        relevance.mayChangeIcon(event, root: root)
    }
}

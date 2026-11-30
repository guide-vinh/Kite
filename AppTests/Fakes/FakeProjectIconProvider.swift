import CoreGraphics
import CoreKit
import Foundation

/// A `ProjectIconProviding` for tests: answers each project from `icons` (none for the others), records every lookup,
/// and can hold lookups until `release()`. `mayChangeIcon` answers `changes`.
actor FakeProjectIconProvider: ProjectIconProviding {
    private(set) var requests: [URL] = []
    private var icons: [URL: ProjectIcon] = [:]
    private var isHolding = false
    private var held: [CheckedContinuation<Void, Never>] = []
    nonisolated let changes: Bool

    init(icons: [URL: ProjectIcon] = [:], changes: Bool = true) {
        self.icons = icons
        self.changes = changes
    }

    var heldCount: Int {
        held.count
    }

    func setIcon(_ icon: ProjectIcon?, for url: URL) {
        icons[url] = icon
    }

    func hold() {
        isHolding = true
    }

    func release() {
        isHolding = false
        let waiting = held
        held.removeAll()
        waiting.forEach { $0.resume() }
    }

    func icon(for root: URL, limits _: ProjectIconLimits) async -> ProjectIcon? {
        requests.append(root)
        if isHolding {
            await withCheckedContinuation { held.append($0) }
        }
        return icons[root]
    }

    nonisolated func mayChangeIcon(_: FileChangeEvent, root _: URL) -> Bool {
        changes
    }

    /// A `side` × `side` icon of one colour (a fixture, never a real product's icon).
    static func icon(red: Double, green: Double, blue: Double, side: Int = 64, at url: URL) -> ProjectIcon? {
        guard let context = CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        context.setFillColor(CGColor(red: red, green: green, blue: blue, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: side, height: side))
        return context.makeImage().map { ProjectIcon(image: $0, source: url.appending(path: "logo.png")) }
    }
}

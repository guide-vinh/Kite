import CoreGraphics
import CoreKit
import Foundation
@testable import Kite

/// Invented project icons for the rail renders (no real product's icon): an opaque app icon for the snapshot project,
/// a transparent round mark for maple-web, a dark transparent glyph for kite-site and two recents; the other projects
/// have none and keep their initials.
@MainActor
enum ProjectIconRenderFixture {
    /// The projects that have an icon, in the rail fixture's and the switcher's recents.
    static var projectsWithIcons: [URL] {
        [SnapshotProject.root, ProjectRailFixture.others[0], ProjectRailFixture.others[2]]
            + [ProjectSwitcherRender.recents[0], ProjectSwitcherRender.recents[2]]
    }

    /// A store with every fixture icon already loaded (the others looked up and found without one).
    static func store(alsoLookingUp others: [URL] = ProjectRailFixture.others) async -> ProjectIconStore {
        var icons: [URL: ProjectIcon] = [:]
        let painters: [(CGContext, Int) -> Void] = [appIcon, roundMark, darkGlyph, roundMark, appIcon]
        for (url, paint) in zip(projectsWithIcons, painters) {
            icons[url] = image(side: Limits.projectIcons.pixelSize, paint).map { ProjectIcon(image: $0, source: url) }
        }
        let store = ProjectIconStore(provider: FakeProjectIconProvider(icons: icons), isEnabled: true)
        for url in Set(projectsWithIcons + others + ProjectSwitcherRender.recents) {
            await store.load(url)
        }
        return store
    }

    /// A store where `opaque` has the opaque app icon and `transparent` the round mark; `others` are looked up and
    /// found without one (the README renders, brief RELREADME).
    static func store(opaque: URL, transparent: URL, others: [URL]) async -> ProjectIconStore {
        var icons: [URL: ProjectIcon] = [:]
        for (url, paint) in [(opaque, appIcon), (transparent, roundMark)] as [(URL, (CGContext, Int) -> Void)] {
            icons[url] = image(side: Limits.projectIcons.pixelSize, paint).map { ProjectIcon(image: $0, source: url) }
        }
        let store = ProjectIconStore(provider: FakeProjectIconProvider(icons: icons), isEnabled: true)
        for url in Set([opaque, transparent] + others) {
            await store.load(url)
        }
        return store
    }

    private static func image(side: Int, _ paint: (CGContext, Int) -> Void) -> CGImage? {
        guard let context = CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        paint(context, side)
        return context.makeImage()
    }

    /// An opaque square: a violet-to-teal gradient with a white diamond.
    private static func appIcon(_ context: CGContext, _ side: Int) {
        let size = CGFloat(side)
        let colors = [
            CGColor(red: 0.45, green: 0.3, blue: 0.9, alpha: 1), CGColor(red: 0.1, green: 0.75, blue: 0.7, alpha: 1),
        ]
        let space = CGColorSpaceCreateDeviceRGB()
        if let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil) {
            context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size, y: size), options: [])
        }
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.move(to: CGPoint(x: size / 2, y: size * 0.18))
        context.addLine(to: CGPoint(x: size * 0.78, y: size / 2))
        context.addLine(to: CGPoint(x: size / 2, y: size * 0.82))
        context.addLine(to: CGPoint(x: size * 0.22, y: size / 2))
        context.fillPath()
    }

    /// An orange disc with a white ring inside, its corners transparent (as the provider trims a round favicon).
    private static func roundMark(_ context: CGContext, _ side: Int) {
        let size = CGFloat(side)
        context.setFillColor(CGColor(red: 0.96, green: 0.5, blue: 0.15, alpha: 1))
        context.fillEllipse(in: CGRect(x: 0, y: 0, width: size, height: size))
        context.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.setLineWidth(size * 0.07)
        context.strokeEllipse(in: CGRect(x: size * 0.3, y: size * 0.3, width: size * 0.4, height: size * 0.4))
    }

    /// Three near-black bars on transparency, edge to edge (a dark logo as the provider trims it).
    private static func darkGlyph(_ context: CGContext, _ side: Int) {
        let size = CGFloat(side)
        context.setFillColor(CGColor(red: 0.1, green: 0.1, blue: 0.12, alpha: 1))
        for (index, height) in [0.6, 1, 0.45].enumerated() {
            context.fill(CGRect(x: size * 0.36 * CGFloat(index), y: 0, width: size * 0.28, height: size * height))
        }
    }
}

import AppKit
import CoreKit
import ImageIO
@testable import Kite
import SwiftUI
import Testing
import UniformTypeIdentifiers

/// RAILCORNER (PO 2026-12-03, 0.1.7: a light fringe at the rounded corners of a rail tile showing the project's own
/// icon, most visible on an orange icon; the initials tiles were clean). A tile whose icon fills the avatar
/// (`ProjectIconFit.fill`) shows, at each of the avatar's corners, nothing lighter than the icon's colour and the
/// colour behind the avatar (the rail, or the current tile's plate), channel by channel: no light fringe, no white.
/// (Only lighter is judged: the current tile's plate has a darker inner edge along its own rounded corner, which
/// reaches into the avatar's corner squares.) Checked for a full-bleed
/// icon, icons with their own transparent rounded corners and icons with opaque white corners, light and dark, 1x and
/// 2x, current and not. Rendered with `ImageRenderer`; with `KITE_SNAPSHOT_DIR` set, each tile is also written as an
/// 8x zoomed `railcorner-*.png`.
@MainActor
@Suite(.serialized)
struct ProjectRailIconCornerTests {
    /// The rail behind a tile, light and dark (sRGB).
    private static let backgrounds: [(name: String, scheme: ColorScheme, color: (Double, Double, Double))] = [
        ("light", .light, (0.93, 0.94, 0.96)), ("dark", .dark, (0.12, 0.13, 0.15)),
    ]
    private static let pixelScales: [CGFloat] = [1, 2]
    /// How far (0...1, per channel) a pixel may be lighter than both the backdrop and the icon colour: the 8-bit
    /// rounding of a blend.
    private static let tolerance = 0.02
    /// The band outside the avatar (points) whose lightest pixels stand for the backdrop: clear of the avatar's own
    /// anti-aliased edge, inside the current tile's plate.
    private static let backdropBand: ClosedRange<CGFloat> = 1 ... 3
    /// How the evidence PNGs are zoomed.
    private static let zoom = 8

    @Test func everyCornerIconFillsTheAvatar() async {
        let icons = await ProjectIconCornerFixture.store()
        for kind in ProjectIconCornerFixture.Kind.allCases {
            #expect(icons.fit(for: ProjectIconCornerFixture.url(of: kind)) == .fill, "\(kind)")
        }
    }

    @Test(.tags(.rendering), .runsRendering, arguments: ProjectIconCornerFixture.Kind.allCases)
    func cornersShowNoLightFringe(kind: ProjectIconCornerFixture.Kind) async throws {
        let icons = await ProjectIconCornerFixture.store()
        for background in Self.backgrounds {
            for isCurrent in [false, true] {
                for pixelScale in Self.pixelScales {
                    let label = "\(kind) \(background.name) \(isCurrent ? "current" : "other") \(Int(pixelScale))x"
                    let image = try #require(render(
                        kind: kind, icons: icons, background: background, isCurrent: isCurrent, pixelScale: pixelScale
                    ), "\(label): no render")
                    let pixels = try #require(RenderedPixels(image), "\(label): unreadable")
                    try checkCorners(pixels, pixelScale: pixelScale, label: label)
                    let state = isCurrent ? "current" : "other"
                    let name = "railcorner-\(kind.rawValue)-\(background.name)-\(state)-\(Int(pixelScale))x"
                    try writeEvidence(image, name: name)
                }
            }
        }
    }

    private func render(
        kind: ProjectIconCornerFixture.Kind, icons: ProjectIconStore,
        background: (name: String, scheme: ColorScheme, color: (Double, Double, Double)), isCurrent: Bool,
        pixelScale: CGFloat
    ) -> CGImage? {
        let item = ProjectRailItem(
            url: ProjectIconCornerFixture.url(of: kind),
            snapshot: ProjectRailSnapshot(branch: "main", changedFileCount: 0, hasBellMark: false),
            terminal: ProjectTerminalStatus(isTerminalRunning: false, claude: .none)
        )
        let (red, green, blue) = background.color
        let content = ProjectRailTileContent(
            item: item, isCurrent: isCurrent, isHovered: false, isPressed: false, isFocused: false,
            tileScale: .medium
        )
        .background(Color(.sRGB, red: red, green: green, blue: blue))
        .environment(\.palette, Palette(theme: .kiteSky))
        .environment(\.projectIcons, icons)
        .environment(\.colorScheme, background.scheme)
        let renderer = ImageRenderer(content: content)
        renderer.scale = pixelScale
        return renderer.cgImage
    }

    /// No pixel in the square of the corner radius at each of the avatar's corners is lighter, on any channel, than
    /// both the backdrop (`lightestAround`) and the icon's orange.
    private func checkCorners(_ pixels: RenderedPixels, pixelScale: CGFloat, label: String) throws {
        let side = Layout.projectRailAvatarSize.base * pixelScale
        let originX = (Layout.projectRailWidth.base * pixelScale - side) / 2
        let originY = (Layout.projectRailTileHeight.base * pixelScale - side) / 2
        let backdrop = try lightestAround(
            CGRect(x: originX, y: originY, width: side, height: side), in: pixels, pixelScale: pixelScale
        )
        let orange = ProjectIconCornerFixture.orange
        let icon = [orange.red, orange.green, orange.blue]
        let corner = Int((Layout.Radius.avatar * pixelScale).rounded(.up))
        let left = Int(originX.rounded(.down)), top = Int(originY.rounded(.down))
        let right = Int((originX + side).rounded(.up)), bottom = Int((originY + side).rounded(.up))
        var worst: (excess: Double, x: Int, y: Int, pixel: [Double]) = (0, 0, 0, [])
        for (xs, ys) in [
            (left ..< left + corner, top ..< top + corner),
            (right - corner ..< right, top ..< top + corner),
            (left ..< left + corner, bottom - corner ..< bottom),
            (right - corner ..< right, bottom - corner ..< bottom),
        ] {
            for y in ys {
                for x in xs {
                    let pixel = try #require(pixels.color(x: x, y: y))
                    let excess = zip(pixel, zip(backdrop, icon)).map { value, ends in
                        max(value - max(ends.0, ends.1), 0)
                    }.max() ?? 0
                    if excess > worst.excess {
                        worst = (excess, x, y, pixel)
                    }
                }
            }
        }
        #expect(
            worst.excess <= Self.tolerance,
            "\(label): pixel (\(worst.x), \(worst.y)) \(worst.pixel) is lighter than \(backdrop) and \(icon)"
        )
    }

    /// The lightest value of each channel in the band `backdropBand` points wide just outside `avatar` (pixels):
    /// what is behind the avatar, the rail or the current tile's plate with its inner edge, before any icon pixel.
    private func lightestAround(_ avatar: CGRect, in pixels: RenderedPixels, pixelScale: CGFloat) throws -> [Double] {
        let outerBand = Self.backdropBand.upperBound * pixelScale
        let innerBand = Self.backdropBand.lowerBound * pixelScale
        let outer = avatar.insetBy(dx: -outerBand, dy: -outerBand)
        let inner = avatar.insetBy(dx: -innerBand, dy: -innerBand)
        var lightest = [0.0, 0.0, 0.0]
        for y in Int(outer.minY) ..< Int(outer.maxY) {
            for x in Int(outer.minX) ..< Int(outer.maxX)
                where !inner.contains(CGPoint(x: CGFloat(x) + 0.5, y: CGFloat(y) + 0.5))
            {
                let pixel = try #require(pixels.color(x: x, y: y))
                lightest = zip(lightest, pixel).map { max($0, $1) }
            }
        }
        return lightest
    }

    /// The tile zoomed `zoom` times without smoothing, as a PNG in the snapshot directory (only when rendering).
    private func writeEvidence(_ image: CGImage, name: String) throws {
        guard SnapshotRenderer.isRendering, let directory = try SnapshotRenderer.outputDirectory() else {
            return
        }
        let width = image.width * Self.zoom, height = image.height * Self.zoom
        let context = try #require(RenderedPixels.context(width: width, height: height))
        context.interpolationQuality = .none
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        let zoomed = try #require(context.makeImage())
        let url = directory.appending(path: "\(name).png")
        let destination = try #require(CGImageDestinationCreateWithURL(
            url as CFURL, UTType.png.identifier as CFString, 1, nil
        ))
        CGImageDestinationAddImage(destination, zoomed, nil)
        #expect(CGImageDestinationFinalize(destination), "\(name): not written")
    }
}

/// A rendered image's pixels in 8-bit sRGB, rows from the top.
private struct RenderedPixels {
    let width: Int
    let height: Int
    let bytes: [UInt8]

    init?(_ image: CGImage) {
        guard let context = Self.context(width: image.width, height: image.height) else {
            return nil
        }
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        guard let data = context.data else {
            return nil
        }
        width = image.width
        height = image.height
        bytes = Array(UnsafeBufferPointer(start: data.assumingMemoryBound(to: UInt8.self), count: width * height * 4))
    }

    /// The pixel at (`x`, `y`) from the top-left, as sRGB channels 0...1 (un-premultiplied over nothing: the
    /// renders are opaque).
    func color(x: Int, y: Int) -> [Double]? {
        guard (0 ..< width).contains(x), (0 ..< height).contains(y) else {
            return nil
        }
        let start = (y * width + x) * 4
        return (0 ..< 3).map { Double(bytes[start + $0]) / 255 }
    }

    static func context(width: Int, height: Int) -> CGContext? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else {
            return nil
        }
        return CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
    }
}

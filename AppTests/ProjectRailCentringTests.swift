import AppKit
@testable import Kite
import SwiftUI
import Testing

/// RAILCENTER (PO 2026-12-01: "the icons are small, and there is a lot left over on the right"): the collapsed rail's
/// content is centred in the rail as the window shows it, from the window's edge to the panel after it (with the
/// sidebar hidden that panel moves clear of the traffic lights, `SidebarHiddenMainLayout`): the avatars, the
/// Coordinator's hairline and glyph and the footer's have equal left and right margins (within 1 pt), and the badges
/// stay inside the rail, out of the gaps between the tiles. Measured on a capture, at every text size, light and dark.
@MainActor
@Suite(.tags(.rendering), .runsRendering, .serialized)
struct ProjectRailCentringTests {
    /// Room on the right of the rail, so ink past the rail's edge would show.
    private static let spare: CGFloat = 40
    /// The tallest the rail's content is at Medium, scaled by the text size, so all six tiles fit without "+N".
    private static let baseHeight: CGFloat = 760
    /// The most two margins may differ.
    private static let tolerance: CGFloat = 1
    /// The fixture's tiles without badges (SwiftTerm, api-gateway): their ink is the avatar alone.
    private static let plainTiles = [2, 4]

    @Test(arguments: UITextSize.allCases)
    func collapsedRailContentIsCentred(size: UITextSize) async throws {
        let fixture = ProjectRailFixture()
        await fixture.pollOnce()
        defer { fixture.stop() }
        for (appearance, name) in [(NSAppearance.Name.aqua, "light"), (.darkAqua, "dark")] {
            let rail = try await RailCapture.make(rail: fixture.rail, size: size, appearance: appearance)
            try check(rail, label: "\(size) \(name)")
        }
    }

    private func check(_ rail: RailCapture, label: String) throws {
        let visible = rail.visibleWidth
        for index in Self.plainTiles {
            let ink = try #require(rail.ink(in: rail.tileBand(index)), "\(label) tile \(index): no ink")
            expectCentred(ink, in: visible, "\(label) tile \(index)")
        }
        let coordinator = try #require(rail.ink(in: rail.coordinatorBand), "\(label) coordinator: no ink")
        expectCentred(coordinator, in: visible, "\(label) coordinator divider")
        let footer = try #require(rail.ink(in: rail.footerBand), "\(label) footer: no ink")
        expectCentred(footer, in: visible, "\(label) footer divider")
        for index in 0 ..< rail.tileCount {
            let band = rail.tileBand(index, includingBar: false)
            let ink = try #require(rail.ink(in: band), "\(label) tile \(index): no ink")
            #expect(ink.maxX <= rail.columnWidth, "\(label) tile \(index): a badge leaves the rail (\(ink))")
        }
        for gap in rail.gapLines {
            #expect(rail.ink(in: gap) == nil, "\(label): a badge reaches into the gap at y \(gap.minY)")
        }
    }

    private func expectCentred(_ ink: CGRect, in visible: CGFloat, _ label: String) {
        let left = ink.minX
        let right = visible - ink.maxX
        #expect(abs(left - right) <= Self.tolerance, "\(label): left \(left), right \(right), rail \(visible)")
    }

    /// The collapsed rail hosted alone at its column's width on a plain backdrop, captured.
    @MainActor
    struct RailCapture {
        let image: NSBitmapImageRep
        let frameView: NSView
        let contentOrigin: CGPoint
        let background: NSColor
        let scale: UIScale
        let tileScale: UIScale
        let columnWidth: CGFloat
        let visibleWidth: CGFloat
        let height: CGFloat
        let tileCount: Int

        static func make(
            rail: ProjectRailViewModel, size: UITextSize, appearance: NSAppearance.Name
        ) async throws -> Self {
            let scale = size.scale
            let column = rail.railWidth(at: scale)
            let windowSize = NSSize(width: column + spare, height: (baseHeight * scale.factor).rounded())
            let view = ProjectRailView(viewModel: rail, current: SnapshotProject.root, errors: nil)
                .frame(width: column)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .background(Color(nsColor: .windowBackgroundColor))
                .environment(\.uiScale, scale)
            let window = SnapshotRenderer.window(with: view, appearance: appearance, size: windowSize)
            defer { window.close() }
            let image = try #require(await SnapshotRenderer.capture(window))
            let frameView = try #require(window.contentView?.superview ?? window.contentView)
            let content = try #require(window.contentView)
            let origin = CapturePixels.place(of: content, in: frameView).origin
            let corner = CGPoint(x: origin.x + windowSize.width - 1, y: origin.y + windowSize.height / 2)
            let background = try #require(CapturePixels.color(in: image, at: corner, frameView: frameView))
            let shift = SidebarHiddenMainLayout.resolve(window: .measuredDefault, contentLeadingEdge: column).panelShift
            return Self(
                image: image, frameView: frameView, contentOrigin: origin, background: background, scale: scale,
                tileScale: rail.tileScale(at: scale), columnWidth: column, visibleWidth: column + shift,
                height: windowSize.height, tileCount: rail.items.count
            )
        }

        private var rows: [CGRect] {
            ProjectRailDropTarget.rowFrames(
                count: tileCount, top: scale.length(Layout.projectRailTopPadding),
                rowHeight: tileScale.length(Layout.projectRailTileHeight),
                gap: tileScale.length(Layout.projectRailTileGap)
            ).map { $0.offsetBy(dx: 0, dy: ProjectRailCoordinatorTile.height(at: scale, isExpanded: false)) }
        }

        /// Tile `index`'s row, as wide as the window; without the active bar's columns when `includingBar` is false.
        func tileBand(_ index: Int, includingBar: Bool = true) -> CGRect {
            let row = rows[index]
            let bar = includingBar ? 0 : Layout.projectRailActiveBarSize.width + 1
            return CGRect(x: bar, y: row.minY, width: columnWidth + spare - bar, height: row.height)
        }

        /// One pixel row in the middle of each gap between two tiles.
        var gapLines: [CGRect] {
            zip(rows, rows.dropFirst()).map { above, below in
                CGRect(x: 0, y: ((above.maxY + below.minY) / 2).rounded(.down), width: columnWidth + spare, height: 1)
            }
        }

        /// The Coordinator's glyph and the hairline under it.
        var coordinatorBand: CGRect {
            let top = scale.length(Layout.projectRailTopPadding)
            return CGRect(
                x: 0, y: top, width: columnWidth + spare,
                height: ProjectRailCoordinatorTile.height(at: scale, isExpanded: false) - top
            )
        }

        /// The footer's hairline and glyphs (three buttons: the rail is not forced collapsed).
        var footerBand: CGRect {
            let buttons = 3 * scale.length(Layout.projectRailFooterButtonSize)
                + 2 * scale.length(Layout.projectRailFooterSpacing)
            let footer = scale.length(Layout.projectRailFooterHairlineGap) + Layout.hairlineWidth + buttons
            let bottom = scale.length(Layout.projectRailBottomPadding)
            return CGRect(x: 0, y: height - bottom - footer, width: columnWidth + spare, height: footer)
        }

        /// The horizontal extent (and vertical, of the band) of every pixel in `band` that is not the backdrop, in
        /// the content's points; `nil` when there is none.
        func ink(in band: CGRect) -> CGRect? {
            let pixelScale = CGFloat(image.pixelsWide) / frameView.bounds.width
            let rect = band.offsetBy(dx: contentOrigin.x, dy: contentOrigin.y)
            var minColumn = Int.max
            var maxColumn = Int.min
            for row in Int(rect.minY * pixelScale) ..< Int(rect.maxY * pixelScale) {
                for column in Int(rect.minX * pixelScale) ..< Int(rect.maxX * pixelScale) {
                    guard let pixel = image.colorAt(x: column, y: row)?.usingColorSpace(.sRGB),
                          !CapturePixels.same(pixel, background)
                    else {
                        continue
                    }
                    minColumn = min(minColumn, column)
                    maxColumn = max(maxColumn, column)
                }
            }
            guard minColumn <= maxColumn else {
                return nil
            }
            let minX = CGFloat(minColumn) / pixelScale - contentOrigin.x
            let maxX = CGFloat(maxColumn + 1) / pixelScale - contentOrigin.x
            return CGRect(x: minX, y: band.minY, width: maxX - minX, height: band.height)
        }
    }
}

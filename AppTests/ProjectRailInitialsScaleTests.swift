import AppKit
@testable import Kite
import SwiftUI
import Testing

/// RAILINITIALS (LIVEBADGE on 0.1.5 and main 498c5809): in a project window the collapsed tiles' initials were drawn
/// at the window's text size while the tile around them was drawn at the grown tile scale (RAILCENTER, ADR 2026-12-01
/// collapsed-rail-centred). The project's views are hosted in `ProjectSlotHost`, whose hosted graph gets a copy of the
/// window's environment; in it, the tile style's `\.uiScale` override reached the tile's own drawing but not the
/// initials' `uiFont` under it. Here the rail is hosted the same way and each tile's initials' ink height is measured
/// at launch, after expand → collapse and after a live text-size change, at every text size: each equals the height
/// in the same rail hosted directly in a window, where the tile's scale always arrived.
@MainActor
@Suite(.tags(.rendering), .runsRendering, .serialized)
struct ProjectRailInitialsScaleTests {
    /// How far an initials' ink height may differ from the reference, in pixels (anti-aliasing).
    private static let tolerancePixels = 1
    /// The half-width, as a share of the rail column, of the band around its centre where initials are looked for:
    /// clear of the badges at the avatars' corners.
    private static let centreShare: CGFloat = 0.12
    /// The least channel value of the initials' white (anti-aliased edges below it are not counted).
    private static let inkThreshold: CGFloat = 0.8

    @Test(arguments: UITextSize.allCases)
    func initialsFollowTheTileAtLaunchAfterAToggleAndAfterATextSizeChange(size: UITextSize) async throws {
        let fixture = await ProjectRailFixture.badgeMix()
        defer { fixture.stop() }
        let column = fixture.rail.railWidth(at: size.scale)
        let plain = plainRail(fixture.rail, size: size)
        let reference = try await initialsHeights(in: plain, column: column)
        plain.close()
        #expect(reference.count == fixture.rail.items.count, "\(size): reference \(reference)")

        let project = SnapshotProject(gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)))
        let workspace = try #require(await project.open())
        let state = SlotHostedRail.State(size: size)
        let window = SnapshotRenderer.window(
            with: SlotHostedRail(state: state, workspace: workspace, rail: fixture.rail), appearance: .darkAqua
        )
        let launch = try await initialsHeights(in: window, column: column)
        fixture.rail.setExpanded(true)
        _ = try await SnapshotRenderer.capture(window)
        fixture.rail.setExpanded(false)
        let toggled = try await initialsHeights(in: window, column: column)
        state.size = Self.other(than: size)
        _ = try await SnapshotRenderer.capture(window)
        state.size = size
        let changed = try await initialsHeights(in: window, column: column)
        window.close()
        await project.close()

        let states = [("launch", launch), ("after a toggle", toggled), ("after a text-size change", changed)]
        for (name, heights) in states {
            #expect(heights.count == reference.count, "\(size) \(name): \(heights), reference \(reference)")
            for (height, expected) in zip(heights, reference) {
                #expect(
                    abs(height - expected) <= Self.tolerancePixels,
                    "\(size) \(name): \(heights), reference \(reference)"
                )
            }
        }
    }

    /// The text size a live change starts from: the next one, so every size is also reached by a change.
    private static func other(than size: UITextSize) -> UITextSize {
        let all = UITextSize.allCases
        let index = all.firstIndex(of: size) ?? all.startIndex
        return all[(all.index(after: index) == all.endIndex) ? all.startIndex : all.index(after: index)]
    }

    /// The collapsed rail hosted directly in a window (no slot host), at the window's leading edge as in the slot.
    private func plainRail(_ rail: ProjectRailViewModel, size: UITextSize) -> NSWindow {
        let view = ProjectRailView(viewModel: rail, current: SnapshotProject.root, errors: nil)
            .frame(width: rail.railWidth(at: size.scale))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color(nsColor: .windowBackgroundColor))
            .environment(\.uiScale, size.scale)
        return SnapshotRenderer.window(with: view, appearance: .darkAqua)
    }

    /// The ink height, in pixels, of each tile's initials, top to bottom: the runs of pixel rows with white ink in a
    /// narrow band around the centre of the rail column (`column` points wide, at the content's leading edge).
    private func initialsHeights(in window: NSWindow, column: CGFloat) async throws -> [Int] {
        let image = try #require(await SnapshotRenderer.capture(window))
        let frameView = try #require(window.contentView?.superview ?? window.contentView)
        let content = try #require(window.contentView)
        let origin = CapturePixels.place(of: content, in: frameView).origin
        let pixelScale = CGFloat(image.pixelsWide) / frameView.bounds.width
        let centre = Int(((origin.x + column / 2) * pixelScale).rounded())
        let half = Int((column * Self.centreShare * pixelScale).rounded())
        var heights: [Int] = []
        var run = 0
        for row in Int(origin.y * pixelScale) ..< image.pixelsHigh {
            if (centre - half ... centre + half).contains(where: { isInitialsInk(image.colorAt(x: $0, y: row)) }) {
                run += 1
            } else if run > 0 {
                heights.append(run)
                run = 0
            }
        }
        return heights
    }

    /// The initials' white (the coordinator glyph, footer glyphs and plates are greyer).
    private func isInitialsInk(_ color: NSColor?) -> Bool {
        guard let color = color?.usingColorSpace(.sRGB) else {
            return false
        }
        return min(color.redComponent, color.greenComponent, color.blueComponent) > Self.inkThreshold
    }
}

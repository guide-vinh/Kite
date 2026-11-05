import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Floating Glass shell (brief 27 round 2, piece 1): the floating panel container, the Reduce Transparency fallback
/// of the glass, and the rail column staying visible when the sidebar column is hidden.
@MainActor
struct FloatingGlassShellTests {
    private static let insets = NSEdgeInsets(top: 8, left: 2, bottom: 4, right: 6)
    private static let windowSize = NSSize(width: 600, height: 600)

    // MARK: FloatingPanelView

    @Test func panelIsInsetAndContentFillsIt() {
        let content = NSView()
        let panel = FloatingPanelView(content: content, insets: Self.insets)
        panel.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        panel.layoutSubtreeIfNeeded()
        let frame = panel.panelFrame
        let expected = NSRect(x: 2, y: 4, width: 292, height: 188) // 300 x 200 minus the insets.
        #expect(frame == expected, "\(frame)")
        // Not flipped: the bottom inset (4) is at the origin.
        #expect(content.frame.size == frame.size)
        #expect(content.frame.origin == .zero)
    }

    @Test func panelClipsToItsRadiusWithHairlineAndShadowPath() throws {
        let content = NSView()
        let panel = FloatingPanelView(content: content, insets: Layout.shellMainPanelInsets)
        panel.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        panel.layoutSubtreeIfNeeded()
        let clip = try #require(content.superview?.layer)
        #expect(clip.masksToBounds)
        #expect(clip.cornerRadius == Layout.shellPanelCornerRadius)
        #expect(clip.cornerCurve == .continuous)
        #expect(clip.borderWidth == Layout.shellPanelHairlineWidth)
        let shadow = try #require(panel.subviews.first { $0 !== content.superview }?.layer)
        #expect(shadow.shadowPath?.boundingBox.size == panel.panelFrame.size)
        #expect(shadow.shadowRadius == Layout.shellPanelShadowRadius)
        #expect(shadow.shadowOpacity == (Layout.shellPanelsHaveShadow ? 1 : 0))
        // The content itself is never given a shadow (no offscreen pass for SwiftTerm or the editor).
        #expect(content.layer?.shadowOpacity ?? 0 == 0)
    }

    /// The drag band is behind the panel (first subview), full width, from the top edge to `dragBandHeight` below the
    /// panel's top; without a band height there is no drag view.
    @Test func dragBandCoversTheTopGutterAndTheRowBehindThePanel() throws {
        let panel = FloatingPanelView(content: NSView(), insets: Self.insets)
        panel.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        #expect(!panel.subviews.contains { $0 is WindowDragView })
        panel.dragBandHeight = 30
        panel.layoutSubtreeIfNeeded()
        let band = try #require(panel.subviews.first as? WindowDragView)
        #expect(band.frame == NSRect(x: 0, y: 162, width: 300, height: 38)) // Top inset 8 + 30, not flipped.
        panel.dragBandHeight = 0
        #expect(!panel.subviews.contains { $0 is WindowDragView })
    }

    @Test(arguments: [NSAppearance.Name.aqua, .darkAqua])
    func panelColoursResolveInItsAppearance(_ appearanceName: NSAppearance.Name) throws {
        let panel = FloatingPanelView(content: NSView(), insets: Self.insets)
        panel.appearance = NSAppearance(named: appearanceName)
        panel.borderColor = KiteTheme.nsColor(.separator, theme: .kiteSky)
        panel.shadowColor = KiteTheme.nsColor(.panelShadow, theme: .kiteSky)
        let expectedBorder = try AppearanceColorResolver.asset(.separator, theme: .kiteSky, in: appearanceName)
        let expectedShadow = try AppearanceColorResolver.asset(.panelShadow, theme: .kiteSky, in: appearanceName)
        let clip = try #require(panel.subviews.last?.layer)
        let shadow = try #require(panel.subviews.first?.layer)
        let pairs = [(Self.rgba(clip.borderColor), expectedBorder), (Self.rgba(shadow.shadowColor), expectedShadow)]
        for (actual, expected) in pairs {
            #expect(PixelProbe.matches(actual, expected), "\(String(describing: actual)) vs \(expected)")
            #expect(abs((actual?.alpha ?? -1) - expected.alpha) <= PixelProbe.tolerance)
        }
    }

    // MARK: Reduce Transparency

    @Test(arguments: [NSAppearance.Name.aqua, .darkAqua])
    func reduceTransparencyDrawsTheFlatShellColour(_ appearanceName: NSAppearance.Name) async throws {
        let window = HostingWindowFactory.makeWindow(
            with: SidebarBackground().environment(\.reducesTransparency, true),
            size: Self.windowSize,
            appearance: appearanceName
        )
        defer { window.close() }
        let expected = try await Self.reference(Palette(theme: .kiteSky).shellBackground, appearanceName)
        let point = CGPoint(x: Self.windowSize.width / 2, y: Self.windowSize.height / 2)
        #expect(
            await Poll.until { PixelProbe.matches(PixelProbe.color(in: window, at: point), expected) },
            "\(String(describing: PixelProbe.color(in: window, at: point))) vs \(expected)"
        )
        #expect(Self.effectViews(in: window.contentView).isEmpty)
    }

    @Test func glassUsesTheMaterialWithoutReduceTransparency() async {
        let window = HostingWindowFactory.makeWindow(
            with: SidebarBackground().environment(\.reducesTransparency, false),
            size: Self.windowSize
        )
        defer { window.close() }
        #expect(await Poll.until { !Self.effectViews(in: window.contentView).isEmpty })
        #expect(Self.effectViews(in: window.contentView).allSatisfy { $0.material == Palette.sidebarMaterial })
    }

    // MARK: Rail column

    /// The rail is its own column before the split view: with the sidebar column hidden (`.detailOnly`) the rail is
    /// still drawn and the detail starts right after it; with it shown, the sidebar starts there. Both with the rail
    /// collapsed and expanded: the content starts after the rail's current column width.
    @Test(arguments: [true, false], [false, true])
    func railStaysWhenTheSidebarIsHidden(sidebarShown: Bool, railExpanded: Bool) async throws {
        let project = SnapshotProject(gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)))
        let workspace = try #require(await project.open())
        let rail = ProjectRailFixture()
        rail.rail.setExpanded(railExpanded)
        let content = ProjectRailSidebar(workspace: workspace) {
            NavigationSplitView(columnVisibility: .constant(sidebarShown ? .all : .detailOnly)) {
                Color.red
            } detail: {
                Color.blue
            }
        }
        .environment(\.projectRail, rail.rail)
        let window = HostingWindowFactory.makeWindow(with: content, size: Self.windowSize, appearance: .aqua)
        defer { window.close() }
        let railFill = try await Self.reference(Palette(theme: .kiteSky).railBackground, .aqua)
        let railPoint = CGPoint(x: Layout.projectRailWidth / 2, y: Self.windowSize.height * 0.7)
        let next = CGPoint(x: rail.rail.columnWidth + 20, y: Self.windowSize.height / 2)
        let nextColour = sidebarShown ? RGBA(hex: 0xFF0000) : RGBA(hex: 0x0000FF)
        #expect(
            await Poll.until { PixelProbe.matches(PixelProbe.color(in: window, at: railPoint), railFill) },
            "\(String(describing: PixelProbe.color(in: window, at: railPoint))) vs \(railFill)"
        )
        let shown = await Poll.until {
            guard let colour = PixelProbe.color(in: window, at: next) else {
                return false
            }
            return Self.dominantChannel(colour) == Self.dominantChannel(nextColour)
        }
        #expect(shown, "after the rail: \(String(describing: PixelProbe.color(in: window, at: next)))")
        rail.stop()
        await project.close()
    }

    // MARK: Helpers

    /// `colour` as the same hosted-window capture draws it: a SwiftUI fill comes out of `cacheDisplay` slightly off
    /// its asset value (colour management), so pixels are compared with a reference fill drawn the same way.
    private static func reference(_ colour: Color, _ appearanceName: NSAppearance.Name) async throws -> RGBA {
        let window = HostingWindowFactory.makeWindow(with: colour, size: windowSize, appearance: appearanceName)
        defer { window.close() }
        let point = CGPoint(x: windowSize.width / 2, y: windowSize.height / 2)
        _ = await Poll.until { PixelProbe.color(in: window, at: point) != nil }
        return try #require(PixelProbe.color(in: window, at: point))
    }

    private static func rgba(_ color: CGColor?) -> RGBA? {
        guard let color = color.flatMap({ NSColor(cgColor: $0)?.usingColorSpace(.sRGB) }) else {
            return nil
        }
        return RGBA(
            red: Double(color.redComponent), green: Double(color.greenComponent), blue: Double(color.blueComponent),
            alpha: Double(color.alphaComponent)
        )
    }

    /// Red or blue: which of the two stands out (system colours shift `Color.red`/`.blue` from pure sRGB).
    private static func dominantChannel(_ colour: RGBA) -> String {
        colour.red > colour.blue ? "red" : "blue"
    }

    private static func effectViews(in view: NSView?) -> [NSVisualEffectView] {
        guard let view else {
            return []
        }
        let own = (view as? NSVisualEffectView).map { [$0] } ?? []
        return own + view.subviews.flatMap { effectViews(in: $0) }
    }
}

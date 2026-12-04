import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Floating Glass shell (brief 27 round 2, pieces 1 and A): the floating panel container (stroke, two shadows, focus
/// elevation), the shell's glass / flat / High Contrast styles, and the rail column staying visible when the sidebar
/// column is hidden.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct FloatingGlassShellTests {
    private static let insets = NSEdgeInsets(top: 8, left: 2, bottom: 4, right: 6)
    private static let windowSize = NSSize(width: 600, height: 600)
    /// Inside the glow's held band (top-left origin; held for `shellGlowHoldFraction` of `shellGlowHeight`).
    private static let inGlow = CGPoint(x: 300, y: 20)
    /// Below the glow (it is clear from `Layout.shellGlowHeight` down).
    private static let belowGlow = CGPoint(x: 300, y: 560)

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

    /// Spec §3–§5: radius 10 continuous, 1 pt inner stroke on the clip layer, and two shadow layers below it (the
    /// ambient one first, then the contact one), each with an explicit path the panel's size and the level-1 values.
    @Test func panelClipsToItsRadiusWithStrokeAndTwoShadowLayers() throws {
        let content = NSView()
        let panel = FloatingPanelView(content: content, insets: Layout.shellMainPanelInsets)
        panel.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        panel.layoutSubtreeIfNeeded()
        let clip = try #require(content.superview?.layer)
        #expect(clip.masksToBounds)
        #expect(clip.cornerRadius == 10 && Layout.Radius.panel == 10)
        #expect(clip.cornerCurve == .continuous)
        #expect(clip.borderWidth == 1 && Layout.panelStrokeWidth == 1)
        #expect(panel.subviews.count == 3)
        let ambient = try #require(panel.subviews.first?.layer)
        let contact = try #require(panel.subviews.dropFirst().first?.layer)
        #expect(panel.subviews.last === content.superview) // The clip view is above both shadows.
        for (layer, shadow) in [(contact, Elevation.panelContact), (ambient, Elevation.panelResting)] {
            #expect(layer.shadowPath?.boundingBox.size == panel.panelFrame.size)
            #expect(layer.shadowOpacity == 1)
            #expect(layer.shadowRadius == shadow.blur / 2)
            #expect(layer.shadowOffset == CGSize(width: 0, height: -shadow.offsetY))
        }
        #expect(Elevation.panelContact == ElevationShadow(offsetY: 1, blur: 3))
        #expect(Elevation.panelResting == ElevationShadow(offsetY: 4, blur: 12))
        #expect(Elevation.panelFocused == ElevationShadow(offsetY: 10, blur: 28))
        // The content itself is never given a shadow (no offscreen pass for the terminal or the editor).
        #expect(content.layer?.shadowOpacity ?? 0 == 0)
    }

    /// The 8 pt gutters of spec §2: the main panel 8 from the top and the sides, half the gutter on each side of the
    /// (clear) divider, so 8 between the two panels.
    @Test func panelInsetsAreTheSpecGutters() {
        #expect(Layout.panelGutter == 8)
        let main = Layout.shellMainPanelInsets
        let bottom = Layout.shellBottomPanelInsets
        #expect(main.top == 8 && main.left == 8 && main.right == 8 && bottom.bottom == 8)
        #expect(main.bottom + bottom.top == 8)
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
        panel.strokeColor = KiteTheme.nsColor(.panelStroke, theme: .kiteSky)
        panel.contactShadowColor = KiteTheme.nsColor(.chipShadow, theme: .kiteSky)
        panel.ambientShadowColor = KiteTheme.nsColor(.panelShadow, theme: .kiteSky)
        let resolve = { (name: ColorAssetName) in
            try AppearanceColorResolver.asset(name, theme: .kiteSky, in: appearanceName)
        }
        let clip = try #require(panel.subviews.last?.layer)
        let ambient = try #require(panel.subviews.first?.layer)
        let contact = try #require(panel.subviews.dropFirst().first?.layer)
        let pairs = try [
            (Self.rgba(clip.borderColor), resolve(.panelStroke)),
            (Self.rgba(contact.shadowColor), resolve(.chipShadow)),
            (Self.rgba(ambient.shadowColor), resolve(.panelShadow)),
        ]
        for (actual, expected) in pairs {
            #expect(PixelProbe.matches(actual, expected), "\(String(describing: actual)) vs \(expected)")
            #expect(abs((actual?.alpha ?? -1) - expected.alpha) <= PixelProbe.tolerance)
        }
    }

    // MARK: Shell styles (spec §3, §15 Q2)

    /// High Contrast is never glass; the system's Reduce Transparency forces flat whatever the app setting says; the
    /// app's Transparency setting off gives flat.
    @Test func shellStyleFollowsTheThemeTheSystemAndTheSetting() {
        let resolve = ShellGlassStyle.resolve
        #expect(resolve(.kiteSky, false, true) == .glass)
        #expect(resolve(.kiteSky, true, true) == .flat)
        #expect(resolve(.kiteSky, false, false) == .flat)
        #expect(resolve(.kiteSky, true, false) == .flat)
        for system in [false, true] {
            for setting in [false, true] {
                #expect(resolve(.highContrast, system, setting) == .highContrast)
            }
        }
        #expect(ShellGlassStyle.glass.usesMaterial && ShellGlassStyle.glass.drawsGlow)
        #expect(!ShellGlassStyle.flat.usesMaterial && ShellGlassStyle.flat.drawsGlow)
        #expect(!ShellGlassStyle.highContrast.usesMaterial && !ShellGlassStyle.highContrast.drawsGlow)
    }

    /// Flat (system Reduce Transparency on, or the Transparency setting off): `ShellBackground` below the glow,
    /// `ShellGlow` held at the top, and no material view at all.
    @Test(arguments: [NSAppearance.Name.aqua, .darkAqua], [true, false])
    func flatShellDrawsShellBackgroundUnderTheGlow(
        _ appearanceName: NSAppearance.Name,
        systemReducesTransparency: Bool
    ) async throws {
        let shell = ShellGlassBackground()
            .environment(\.reducesTransparency, systemReducesTransparency)
            .environment(\.usesTransparency, systemReducesTransparency) // Setting on with the system flag, else off.
        let window = HostingWindowFactory.makeWindow(with: shell, size: Self.windowSize, appearance: appearanceName)
        defer { window.close() }
        let palette = Palette(theme: .kiteSky)
        try await Self.expect(window, at: Self.belowGlow, matches: palette.shellBackground, appearanceName)
        try await Self.expect(window, at: Self.inGlow, matches: palette.shellGlow, appearanceName)
        #expect(Self.effectViews(in: window.contentView).isEmpty)
    }

    /// High Contrast: `ShellBackground` everywhere (no glow), and no material even with transparency allowed.
    @Test(arguments: [NSAppearance.Name.aqua, .darkAqua])
    func highContrastShellIsFlatWithoutGlow(_ appearanceName: NSAppearance.Name) async throws {
        let palette = Palette(theme: .highContrast)
        let shell = ShellGlassBackground()
            .environment(\.palette, palette)
            .environment(\.reducesTransparency, false)
            .environment(\.usesTransparency, true)
        let window = HostingWindowFactory.makeWindow(with: shell, size: Self.windowSize, appearance: appearanceName)
        defer { window.close() }
        for point in [Self.inGlow, Self.belowGlow] {
            try await Self.expect(window, at: point, matches: palette.shellBackground, appearanceName)
        }
        #expect(Self.effectViews(in: window.contentView).isEmpty)
    }

    /// Glass: one behind-window `underWindowBackground` material that follows the window's active state.
    @Test func glassUsesTheUnderWindowMaterial() async {
        let window = HostingWindowFactory.makeWindow(
            with: ShellGlassBackground().environment(\.reducesTransparency, false),
            size: Self.windowSize
        )
        defer { window.close() }
        #expect(await Poll.until { !Self.effectViews(in: window.contentView).isEmpty })
        let views = Self.effectViews(in: window.contentView)
        #expect(views.count == 1)
        #expect(views.allSatisfy {
            $0.material == .underWindowBackground && $0.blendingMode == .behindWindow
                && $0.state == .followsWindowActiveState
        })
    }

    /// The panel's ambient shadow takes the focused level while the first responder is inside it, and the resting
    /// level again when it leaves; with Reduce Motion the change is instant (no animation on the layer).
    @Test(arguments: [false, true]) func panelElevationFollowsFocus(reducesMotion: Bool) async throws {
        let inside = FocusableView()
        let outside = FocusableView()
        let panel = FloatingPanelView(content: inside, insets: Self.insets)
        panel.reducesMotion = { reducesMotion }
        let root = NSView(frame: NSRect(origin: .zero, size: Self.windowSize))
        root.addSubview(panel)
        root.addSubview(outside)
        panel.frame = root.bounds
        let window = NSWindow(
            contentRect: root.frame, styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = root
        defer { window.close() }
        let ambient = try #require(panel.subviews.first?.layer)
        #expect(window.makeFirstResponder(inside))
        #expect(await Poll.until { panel.isFocused })
        #expect(ambient.shadowOffset.height == -Elevation.panelFocused.offsetY)
        #expect(ambient.shadowRadius == Elevation.panelFocused.layerRadius)
        #expect((ambient.animation(forKey: "panelFocus") != nil) == !reducesMotion)
        #expect(window.makeFirstResponder(outside))
        #expect(await Poll.until { !panel.isFocused })
        #expect(ambient.shadowOffset.height == -Elevation.panelResting.offsetY)
        #expect(ambient.shadowRadius == Elevation.panelResting.layerRadius)
        #expect(Timing.panelFocus == 0.15)
    }

    // MARK: Rail column

    /// The rail is its own column before the split view: with the sidebar hidden (its tool windows hidden) the rail is
    /// still drawn and the detail starts right after it; with it shown, the sidebar starts there. Both with the rail
    /// collapsed and expanded: the content starts after the rail's current column width.
    @Test(arguments: [true, false], [false, true])
    func railStaysWhenTheSidebarIsHidden(sidebarShown: Bool, railExpanded: Bool) async throws {
        let project = SnapshotProject(gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)))
        let workspace = try #require(await project.open())
        let rail = ProjectRailFixture()
        rail.rail.setExpanded(railExpanded)
        let toolWindows = ToolWindowsViewModel(store: FakeSettingsStore())
        if !sidebarShown {
            toolWindows.hide(.files)
        }
        toolWindows.hide(.terminal) // The main panel alone: the probe point is inside it.
        let layout = WorkspaceLayoutViewModel(store: FakeSettingsStore(), saveDebounce: .zero)
        let content = ProjectRailSidebar(workspace: workspace) {
            WorkspaceSplitView(layout: layout, toolWindows: toolWindows) {
                Color.red
            } main: {
                Color.blue
            } bottom: {
                Color.clear
            }
        }
        .background { ShellGlassBackground() }
        .environment(\.projectRail, rail.rail)
        .environment(\.palette, Palette(theme: .highContrast)) // A flat shell without glow: one colour to probe.
        let window = HostingWindowFactory.makeWindow(with: content, size: Self.windowSize, appearance: .aqua)
        defer { window.close() }
        let railFill = try await Self.reference(Palette(theme: .highContrast).shellBackground, .aqua)
        let railPoint = CGPoint(x: Layout.projectRailWidth.base / 2, y: Self.windowSize.height * 0.7)
        let next = CGPoint(x: rail.rail.columnWidth(at: .medium) + 20, y: Self.windowSize.height / 2)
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

    /// The pixel at `point` settles on `colour` (drawn the same way, `reference`).
    private static func expect(
        _ window: NSWindow,
        at point: CGPoint,
        matches colour: Color,
        _ appearanceName: NSAppearance.Name
    ) async throws {
        let expected = try await reference(colour, appearanceName)
        #expect(
            await Poll.until { PixelProbe.matches(PixelProbe.color(in: window, at: point), expected) },
            "\(point): \(String(describing: PixelProbe.color(in: window, at: point))) vs \(expected)"
        )
    }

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

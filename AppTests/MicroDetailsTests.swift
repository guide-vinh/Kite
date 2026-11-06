@testable import Kite
import SwiftUI
import Testing

/// Floating Glass handoff item 13 (piece D): the radius set (spec §5), the elevation levels (§4), the motion table
/// (§8), the type ramp (§6), the inactive-window dimming (§7, §9), the 24 × 24 icon button (§9) and the key cap (§9).
struct MicroDetailsTests {
    @Test func radiusSetIsConcentric() {
        #expect(Layout.Radius.popover == 12)
        #expect(Layout.Radius.panel == 10)
        #expect(Layout.Radius.railButton == 9)
        #expect([Layout.Radius.group, Layout.Radius.avatar, Layout.Radius.badge] == [8, 8, 8])
        #expect([Layout.Radius.chip, Layout.Radius.smallAvatar] == [7, 7])
        #expect([Layout.Radius.row, Layout.Radius.iconButton] == [6, 6])
        #expect([Layout.Radius.crumb, Layout.Radius.segment] == [5, 5])
        #expect(Layout.Radius.keyCap == 4)
        // Concentric: the popover / rail plate is the 32 pt avatar's radius plus its 4 pt inset.
        #expect(Layout.Radius.popover == Layout.Radius.avatar + 4)
        // The segment chip sits 3 pt inside the track: 8 − 3 = 5.
        #expect(Layout.Radius.segment == Layout.Radius.group - 3)
    }

    @Test func elevationLevelsFollowTheSpec() {
        #expect(Elevation.panelContact == ElevationShadow(offsetY: 1, blur: 3))
        #expect(Elevation.panelResting == ElevationShadow(offsetY: 4, blur: 12))
        #expect(Elevation.panelFocused == ElevationShadow(offsetY: 10, blur: 28))
        #expect(Elevation.chip == ElevationShadow(offsetY: 1, blur: 2))
        #expect(Elevation.popover == ElevationShadow(offsetY: 18, blur: 48))
        #expect(Elevation.popover.layerRadius == 24)
    }

    @Test func motionTableFollowsTheSpec() {
        #expect(Timing.chipMove == 0.18)
        #expect(Timing.crossFade == 0.12)
        #expect(Timing.panelFocus == 0.15)
        #expect(Timing.hoverIn == 0.12)
        #expect(Timing.hoverOut == 0.15)
        #expect(Timing.chipPress == 0.08)
        #expect(Timing.popupAppear == 0.16)
        #expect(Timing.popupDismiss == 0.12)
        #expect(Timing.railExpandSpringResponse == 0.3)
        #expect(Timing.railExpandSpringDamping == 0.9)
    }

    @Test func typeRampSteps() {
        let ramp = [
            TypeRamp.caption, TypeRamp.secondary, TypeRamp.hint, TypeRamp.small, TypeRamp.tab, TypeRamp.body,
            TypeRamp.compactTitle, TypeRamp.paneTitle, TypeRamp.field, TypeRamp.display,
        ]
        #expect(ramp == [10.5, 11, 11.5, 12, 12.5, 13, 14, 15, 17, 30])
        // Roles land on the ramp (spec §6).
        #expect(Typography.keyCapGlyphSize == TypeRamp.caption)
        #expect(Typography.countBadgeSize == TypeRamp.caption)
        #expect(Typography.crumbSize == TypeRamp.hint)
        #expect(Typography.navigatorLabelSize == TypeRamp.tab)
        #expect(Typography.sidebarProjectNameSize == TypeRamp.body)
        #expect(Typography.sidebarBranchLineSize == TypeRamp.secondary)
        #expect(Typography.welcomeTitleSize == TypeRamp.display)
        #expect(Typography.welcomeTitleTracking == -0.5)
    }

    @Test func inactiveWindowDimsChromeAndTabs() {
        for state in [ControlActiveState.key, .active] {
            #expect(InactiveWindowDimming.chromeGlyph.opacity(in: state) == 1)
            #expect(InactiveWindowDimming.tab(isSelected: true).opacity(in: state) == 1)
            #expect(InactiveWindowDimming.tab(isSelected: false).opacity(in: state) == 1)
            #expect(InactiveWindowDimming.breadcrumb.opacity(in: state) == 1)
        }
        #expect(InactiveWindowDimming.chromeGlyph.opacity(in: .inactive) == 0.5)
        #expect(InactiveWindowDimming.tab(isSelected: true).opacity(in: .inactive) == 0.6)
        #expect(InactiveWindowDimming.tab(isSelected: false).opacity(in: .inactive) == 0.4)
        #expect(InactiveWindowDimming.breadcrumb.opacity(in: .inactive) == 0.8)
    }

    @Test func iconButtonPlatesFollowTheSurface() {
        #expect(IconButtonState.resolve(isOn: false, isHovered: false, isPressed: false) == .rest)
        #expect(IconButtonState.resolve(isOn: false, isHovered: true, isPressed: false) == .hover)
        #expect(IconButtonState.resolve(isOn: true, isHovered: true, isPressed: false) == .on)
        #expect(IconButtonState.resolve(isOn: true, isHovered: true, isPressed: true) == .pressed)
        #expect(IconButtonState.rest.fill(on: .panel) == nil)
        #expect(IconButtonState.hover.fill(on: .panel) == .cardBackground)
        #expect(IconButtonState.hover.fill(on: .glass) == .hoverFill)
        #expect(IconButtonState.pressed.fill(on: .panel) == .tabStripBackground)
        #expect(IconButtonState.pressed.fill(on: .glass) == .pressedFill)
        #expect(IconButtonState.on.fill(on: .panel) == .accentSoft)
        #expect(IconButtonState.on.glyph == .accentText)
        #expect(IconButtonState.hover.glyph == .secondaryLabel)
        #expect(Layout.iconButtonSize.base == 24)
        #expect(Typography.iconButtonGlyphSize == 15)
        #expect(Layout.iconButtonDisabledOpacity == 0.5)
    }

    @Test func keyCapFollowsTheSpec() {
        #expect(Layout.Radius.keyCap == 4)
        #expect(Typography.keyCapGlyphSize == 10.5)
    }
}

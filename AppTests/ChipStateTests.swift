@testable import Kite
import Testing

/// The chip states of editor tabs, terminal pills and navigator items (Floating Glass spec §9): rest, hover, raised
/// (selected), sunk (pressed), and what each draws.
struct ChipStateTests {
    @Test(arguments: [
        (false, false, false, ChipState.rest),
        (false, true, false, .hover),
        (true, false, false, .selected),
        (true, true, false, .selected),
        (false, false, true, .pressed),
        (false, true, true, .pressed),
        (true, false, true, .pressed),
        (true, true, true, .pressed),
    ])
    func resolve(isSelected: Bool, isHovered: Bool, isPressed: Bool, expected: ChipState) {
        #expect(ChipState.resolve(isSelected: isSelected, isHovered: isHovered, isPressed: isPressed) == expected)
    }

    @Test func restDrawsNothing() {
        #expect(ChipState.rest.fill(on: .glass, theme: .kiteSky) == nil)
        #expect(ChipState.rest.edge(theme: .kiteSky) == nil)
        #expect(!ChipState.rest.castsShadow)
    }

    @Test func hoverIsTheGlassPlateWithoutEdgeOrShadow() {
        #expect(ChipState.hover.fill(on: .glass, theme: .kiteSky) == .hoverFill)
        #expect(ChipState.hover.edge(theme: .kiteSky) == nil)
        #expect(!ChipState.hover.castsShadow)
    }

    @Test func selectedIsTheRaisedChip() {
        #expect(ChipState.selected.fill(on: .glass, theme: .kiteSky) == .chipFill)
        #expect(ChipState.selected.edge(theme: .kiteSky) == .chipHighlight)
        #expect(ChipState.selected.castsShadow)
    }

    /// The hover plate follows the surface: `HoverFill` on the glass and the tab band, one step down
    /// (`TabStripBackground`) on the terminal panel; the raised and sunk chips do not change.
    @Test func hoverPlateFollowsTheSurface() {
        #expect(ChipState.hover.fill(on: .band, theme: .kiteSky) == .hoverFill)
        #expect(ChipState.hover.fill(on: .terminalPanel, theme: .kiteSky) == .tabStripBackground)
        for surface in [ChipSurface.glass, .band, .terminalPanel] {
            #expect(ChipState.selected.fill(on: surface, theme: .kiteSky) == .chipFill)
            #expect(ChipState.pressed.fill(on: surface, theme: .kiteSky) == .chipFill)
            #expect(ChipState.rest.fill(on: surface, theme: .kiteSky) == nil)
        }
    }

    /// Pressed sinks: the same fill, a `PanelStroke` edge instead of the highlight, and no shadow.
    @Test func pressedSinks() {
        #expect(ChipState.pressed.fill(on: .glass, theme: .kiteSky) == .chipFill)
        #expect(ChipState.pressed.edge(theme: .kiteSky) == .panelStroke)
        #expect(!ChipState.pressed.castsShadow)
    }

    /// High Contrast: the raised chip is outlined with `Separator` (its highlight and shadow tokens are clear there).
    @Test func highContrastOutlinesTheRaisedChip() {
        #expect(ChipState.selected.edge(theme: .highContrast) == .separator)
        for theme in ThemeID.allCases where theme != .highContrast {
            #expect(ChipState.selected.edge(theme: theme) == .chipHighlight)
        }
    }

    /// UX2-51: High Contrast hovers with `HoverFill` on every surface (the terminal panel's `TabStripBackground` was
    /// near black on black) and fills the pressed chip with `PressedFill`, so pressed differs from the outlined
    /// selected chip.
    @Test func highContrastHoverShowsAndPressedIsFilled() {
        for surface in [ChipSurface.glass, .band, .terminalPanel] {
            #expect(ChipState.hover.fill(on: surface, theme: .highContrast) == .hoverFill)
            #expect(ChipState.pressed.fill(on: surface, theme: .highContrast) == .pressedFill)
            #expect(ChipState.selected.fill(on: surface, theme: .highContrast) == .chipFill)
        }
        for theme in ThemeID.allCases where theme != .highContrast {
            #expect(ChipState.pressed.fill(on: .glass, theme: theme) == .chipFill)
            #expect(ChipState.hover.fill(on: .terminalPanel, theme: theme) == .tabStripBackground)
        }
    }

    @Test func chipShadowIsLevelTwo() {
        #expect(Elevation.chip == ElevationShadow(offsetY: 1, blur: 2))
        #expect(Layout.Radius.chip == 7)
    }
}

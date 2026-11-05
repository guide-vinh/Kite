@testable import Kite
import Testing

/// The rail's plates on the glass (handoff item 8): hover `HoverFill`; pressed `PressedFill`, sunk; current
/// `PressedFill` + `PanelStroke` + `ChipShadow`. No `RailBackground` / `RailHover` / `RailActive`.
struct ProjectRailPlateTests {
    @Test(arguments: [
        (false, false, false, ProjectRailPlate.none),
        (false, true, false, .hover),
        (true, false, false, .current),
        (true, true, false, .current),
        (false, false, true, .pressed),
        (true, true, true, .pressed),
    ])
    func resolve(isCurrent: Bool, isHovered: Bool, isPressed: Bool, expected: ProjectRailPlate) {
        #expect(ProjectRailPlate.resolve(isCurrent: isCurrent, isHovered: isHovered, isPressed: isPressed) == expected)
    }

    @Test func plates() {
        #expect(ProjectRailPlate.none.fill == nil)
        #expect(ProjectRailPlate.hover.fill == .hoverFill)
        #expect(ProjectRailPlate.pressed.fill == .pressedFill)
        #expect(ProjectRailPlate.current.fill == .pressedFill)
        #expect(ProjectRailPlate.current.edge == .panelStroke)
        #expect(ProjectRailPlate.current.castsShadow)
        for plate in [ProjectRailPlate.none, .hover, .pressed] {
            #expect(plate.edge == nil)
            #expect(!plate.castsShadow)
        }
    }

    /// The second line of an expanded row is `Label` on the pressed / current plate (Secondary is not measured there).
    @Test func secondLineUsesLabelOnThePressedPlate() {
        #expect(ProjectRailPlate.current.usesLabelForSecondaryText)
        #expect(ProjectRailPlate.pressed.usesLabelForSecondaryText)
        #expect(!ProjectRailPlate.hover.usesLabelForSecondaryText)
        #expect(!ProjectRailPlate.none.usesLabelForSecondaryText)
    }
}

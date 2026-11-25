import SwiftUI

extension ProjectRailMoveItem.Direction {
    /// "Move Up" / "Move Down": the title of a rail tile's move item, in its context menu and VoiceOver actions.
    var title: Text {
        switch self {
        case .up: Text("projectRail.menu.moveUp", tableName: "ProjectRail")
        case .down: Text("projectRail.menu.moveDown", tableName: "ProjectRail")
        }
    }
}

import SwiftUI

/// Which part of a Changes row a subview of `GitChangeRowLine` is.
enum GitChangeRowPart: LayoutValueKey, Sendable {
    case name, path, pathFloor, tag, actions

    static let defaultValue = GitChangeRowPart.name
}

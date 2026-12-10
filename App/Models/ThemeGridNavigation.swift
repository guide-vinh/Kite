/// Arrow-key movement through the Settings theme grid (themes in `ThemeID.allCases` order, `columns` per row).
/// Movement stops at the edges instead of wrapping.
enum ThemeGridNavigation {
    enum Direction: Sendable {
        case left, right, up, down
    }

    /// The theme reached from `theme` by one step in `direction`; `theme` itself at an edge.
    static func theme(from theme: ThemeID, moving direction: Direction, columns: Int) -> ThemeID {
        let themes = ThemeID.allCases
        guard columns > 0, let index = themes.firstIndex(of: theme) else {
            return theme
        }
        let target = switch direction {
        case .left: index % columns == 0 ? index : index - 1
        case .right: index % columns == columns - 1 ? index : index + 1
        case .up: index - columns
        case .down: index + columns
        }
        return themes.indices.contains(target) ? themes[target] : theme
    }
}

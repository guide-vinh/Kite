import CoreGraphics

/// Files dragged over the file tree (FR-TREE-24).
extension Layout {
    /// The accent's opacity behind the target folder's rows …
    static let treeDropRowFillOpacity = 0.28
    /// … and behind the whole tree when the target is the project folder.
    static let treeDropAreaFillOpacity = 0.08
    /// The border around the whole tree.
    static let treeDropStroke: CGFloat = 2
    /// How near the tree's top or bottom edge (points) a drag scrolls it …
    static let treeDropScrollZone: CGFloat = 20
    /// … and by how much per drag update.
    static let treeDropScrollStep: CGFloat = 8
}

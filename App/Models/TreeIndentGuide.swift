import CoreGraphics

/// Geometry of the tree's indent guides (pure, tested).
enum TreeIndentGuide {
    /// Leading x of the guide for ancestor `level` (0 = root children): the centre of that level's chevron column
    /// minus half the line width, so the line sits centred under the chevron.
    static func offset(
        level: Int,
        indent: CGFloat = Layout.treeIndentPerLevel.base,
        chevronWidth: CGFloat = Layout.treeDisclosureWidth.base,
        lineWidth: CGFloat = Layout.treeIndentGuideWidth
    ) -> CGFloat {
        CGFloat(level) * indent + (chevronWidth - lineWidth) / 2
    }
}

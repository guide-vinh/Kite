/// How a rail tile joins the tile above it (G5-C, collapsed rail): a child tile hangs from its main repository's tile
/// or from a sibling child by a short line; anything else stands alone.
enum ProjectRailJoin: Sendable, Equatable {
    case none
    /// Under its main repository's full-size avatar.
    case parent
    /// Under another child's smaller avatar (the line is longer).
    case sibling
}

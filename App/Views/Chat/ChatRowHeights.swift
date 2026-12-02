import CoreGraphics
import CoreKit

/// The Chat list's measured row heights, by row id, row revision and list width: a row is measured again only when
/// its content changed (a new revision) or the list's width did.
struct ChatRowHeights {
    struct Key: Hashable {
        let id: ChatItem.ID
        let revision: Int
        let width: CGFloat
    }

    private var heights: [Key: CGFloat] = [:]

    subscript(key: Key) -> CGFloat? {
        get { heights[key] }
        set { heights[key] = newValue }
    }

    mutating func removeAll() {
        heights.removeAll()
    }
}

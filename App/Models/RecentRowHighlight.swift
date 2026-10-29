import Foundation

/// Which recent project row sits on the card fill (Kite Sky): the hovered available row, otherwise the first available
/// one. Missing folders are never highlighted (they cannot be opened).
enum RecentRowHighlight {
    static func highlightedID(in items: [RecentProjectItem], hovered: RecentProjectItem.ID?) -> RecentProjectItem.ID? {
        let available = items.filter(\.isAvailable)
        if let hovered, available.contains(where: { $0.id == hovered }) {
            return hovered
        }
        return available.first?.id
    }
}

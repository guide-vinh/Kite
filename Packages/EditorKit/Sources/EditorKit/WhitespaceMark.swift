import Foundation

/// One Show Whitespace mark: a space or a tab, and the character's box in the text view (view coordinates).
struct WhitespaceMark: Equatable {
    let isTab: Bool
    let box: NSRect
}

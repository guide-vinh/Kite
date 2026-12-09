/// How the window chrome keeps the toolbar's title item off the main column's top row (brief 21 fix round 2). While
/// the title is visible (SwiftUI shows it again whenever the navigation title changes) the item lies in the title-bar
/// container above the content and takes the clicks meant for the editor tabs and the window-drag space.
enum ToolbarTitleRemoval: Sendable, Equatable {
    /// SwiftUI removes the item (`.toolbar(removing: .title)`, macOS 15+).
    case swiftUI
    /// macOS 14 fallback: no SwiftUI modifier; `WindowChromeView` keeps the window's `titleVisibility` hidden (SwiftUI
    /// resets it when the navigation title changes), and AppKit then drops the title view from the toolbar.
    case appKit

    /// The branch this system supports.
    static var current: ToolbarTitleRemoval {
        if #available(macOS 15.0, *) {
            .swiftUI
        } else {
            .appKit
        }
    }
}

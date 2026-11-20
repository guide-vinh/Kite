import CoreKit
import SwiftUI

/// The View menu's scrollback items (KX-03, `TerminalBlockCommands`): each move's keymap action and title.
extension TerminalScrollbackMove {
    var shortcutAction: ShortcutAction {
        switch self {
        case .pageUp: .scrollbackPageUp
        case .pageDown: .scrollbackPageDown
        case .top: .scrollbackTop
        case .bottom: .scrollbackBottom
        }
    }

    /// The item's title from the Terminal table (one literal per move, so the compiler extracts each).
    var menuTitle: Text {
        switch self {
        case .pageUp: Text("terminal.menu.scrollbackPageUp", tableName: "Terminal")
        case .pageDown: Text("terminal.menu.scrollbackPageDown", tableName: "Terminal")
        case .top: Text("terminal.menu.scrollbackTop", tableName: "Terminal")
        case .bottom: Text("terminal.menu.scrollbackBottom", tableName: "Terminal")
        }
    }
}

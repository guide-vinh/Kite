import Foundation

/// The selectors of the terminal context menu's output items (`TerminalContextMenu`), implemented by both terminal
/// views as `@objc func selectLastCommandOutput(_:)` and `copyLastCommandOutput(_:)`.
@MainActor
enum TerminalContextMenuAction {
    static let selectLastOutput = Selector(("selectLastCommandOutput:"))
    static let copyLastOutput = Selector(("copyLastCommandOutput:"))
}

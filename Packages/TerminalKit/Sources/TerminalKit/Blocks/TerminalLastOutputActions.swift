import Foundation

/// The context menu's output actions both terminal views implement (`TerminalContextMenuAction` names them).
@MainActor @objc protocol TerminalLastOutputActions {
    func selectLastCommandOutput(_ sender: Any?)
    func copyLastCommandOutput(_ sender: Any?)
}

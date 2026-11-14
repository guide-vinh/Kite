import Foundation

/// The selectors of the terminal context menu's output items (`TerminalContextMenu`), implemented by both terminal
/// views (`TerminalLastOutputActions`).
@MainActor
enum TerminalContextMenuAction {
    static let selectLastOutput = #selector(TerminalLastOutputActions.selectLastCommandOutput(_:))
    static let copyLastOutput = #selector(TerminalLastOutputActions.copyLastCommandOutput(_:))
}

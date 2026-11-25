import Foundation

/// The selectors of the terminal context menu's output items (`TerminalContextMenu`), implemented by both terminal
/// views (`TerminalLastOutputActions`).
@MainActor
enum TerminalContextMenuAction {
    static let selectLastOutput = #selector(TerminalLastOutputActions.selectLastCommandOutput(_:))
    static let copyLastOutput = #selector(TerminalLastOutputActions.copyLastCommandOutput(_:))
    /// Copy Clean (step 50 A11), right after Copy.
    static let copyClean = #selector(TerminalCopyCleanActions.copyClean(_:))
    /// G11: Open Image and Quick Look on a printed image path, first in the menu.
    static let openImage = #selector(TerminalImageMenuActions.openImageFromMenu(_:))
    static let quickLookImage = #selector(TerminalImageMenuActions.quickLookImageFromMenu(_:))
}

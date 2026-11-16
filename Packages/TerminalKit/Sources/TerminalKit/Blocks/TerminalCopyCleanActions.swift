import Foundation

/// Copy Clean (step 50 A11, FR-TERM-70), implemented by both terminal views: the selection's text through
/// `TerminalCleanCopy` onto the view's pasteboard (`TerminalContextMenuAction.copyClean` names it).
@MainActor @objc protocol TerminalCopyCleanActions {
    func copyClean(_ sender: Any?)
}

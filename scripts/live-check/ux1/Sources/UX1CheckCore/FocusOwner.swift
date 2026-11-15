import Foundation

/// Who has the keyboard in the copy, from its AX focused element.
public enum FocusOwner: String, Sendable, Equatable, CaseIterable {
    case editor
    case terminal
    case commitField
    case list
    case textField
    case none
    case other
}

/// Classifies the AX focused element. The labels are the copy's English AX labels (the copy runs with
/// `-AppleLanguages (en)`): the terminal grid "Terminal" (TerminalKit `terminal.accessibility.label`), the code text
/// view "Editor" (EditorKit `editor.accessibility.textView`), the commit field "Commit message"
/// (`git.commit.placeholder`).
public enum FocusClassifier {
    public static let terminalLabel = "Terminal"
    public static let editorLabel = "Editor"
    public static let commitLabel = "Commit message"

    public static func classify(_ node: AXNode?) -> FocusOwner {
        guard let node else { return .none }
        let label = node.label
        switch node.role {
        case "AXTextArea":
            if label == terminalLabel {
                return .terminal
            }
            if label == editorLabel {
                return .editor
            }
            if label == commitLabel {
                return .commitField
            }
            return .other
        case "AXOutline", "AXTable", "AXList", "AXRow", "AXCell":
            return .list
        case "AXTextField", "AXSearchField":
            return .textField
        case "AXWindow", "AXApplication":
            return .none
        default:
            return .other
        }
    }
}

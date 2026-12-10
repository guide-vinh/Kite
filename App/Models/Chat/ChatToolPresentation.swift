import CoreKit
import Foundation

/// How a tool call's one-line row reads (CHATVIEW, design §5): its symbol, its name, its summary (a path inside the
/// tab's folder shown relative to it) and what its trailing column says. Pure.
struct ChatToolPresentation: Equatable, Sendable {
    let symbol: String
    let name: String
    let summary: String
    let trailing: ChatToolTrailing

    init(_ call: ChatToolCall, workingFolder: URL?) {
        symbol = Self.symbol(for: call.name)
        name = call.name
        summary = Self.shortened(call.summary, under: workingFolder)
        trailing = ChatToolTrailing(call)
    }

    static func symbol(for tool: String) -> String {
        switch tool {
        case "Read", "NotebookRead": SymbolName.chatToolRead
        case "Edit", "MultiEdit", "NotebookEdit": SymbolName.chatToolEdit
        case "Write": SymbolName.chatToolWrite
        case "Bash", "BashOutput", "KillShell", "KillBash": SymbolName.chatToolBash
        case "Grep", "Glob", "LS", "ToolSearch": SymbolName.chatToolSearch
        case "WebFetch", "WebSearch": SymbolName.chatToolWeb
        case "Task", "Agent": SymbolName.chatToolAgent
        case "TodoWrite", "TaskCreate", "TaskUpdate": SymbolName.chatToolTodo
        default: SymbolName.chatToolOther
        }
    }

    /// `summary` relative to `folder` when it is an absolute path inside it; unchanged otherwise.
    static func shortened(_ summary: String, under folder: URL?) -> String {
        guard let folder, summary.hasPrefix("/") else {
            return summary
        }
        let file = URL(filePath: summary).standardizedFileURL
        let root = folder.standardizedFileURL
        guard ChatFileLinkResolver.isInside(file, folder: root) else {
            return summary
        }
        return file.pathComponents.dropFirst(root.pathComponents.count).joined(separator: "/")
    }
}

/// The trailing column of a tool row.
enum ChatToolTrailing: Equatable, Sendable {
    case none
    case running
    /// Lines an Edit added and removed.
    case patch(added: Int, removed: Int)
    /// Images in the result and their total size in bytes.
    case images(count: Int, bytes: Int)
    case error
    case interrupted

    init(_ call: ChatToolCall) {
        switch call.status {
        case .running:
            self = .running
        case .error:
            self = .error
        case .interrupted:
            self = .interrupted
        case .ok:
            if let patch = call.editPatch {
                let counts = ChatDiffLines.counts(of: patch)
                self = .patch(added: counts.added, removed: counts.removed)
            } else if !call.images.isEmpty {
                self = .images(count: call.images.count, bytes: call.images.reduce(0) { $0 + $1.byteCount })
            } else {
                self = .none
            }
        }
    }
}

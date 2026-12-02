import CoreKit

/// One row's paths to check for links (CHATVIEW), made on the main actor and resolved off it. Pure apart from the
/// resolver's file check.
struct ChatLinkWork: Sendable {
    enum Source: Sendable {
        case text(String)
        case toolPath(String)
    }

    struct Result: Sendable {
        enum Kind: Sendable {
            case text(ChatLinkedMarkdown)
            case tool(ChatFileLink?)
        }

        let id: ChatItem.ID
        let kind: Kind
    }

    /// Tools whose summary is the file they read or changed.
    static let fileTools: Set<String> = ["Read", "Edit", "MultiEdit", "Write", "NotebookRead", "NotebookEdit"]

    let id: ChatItem.ID
    let source: Source

    /// The work for `item`, nil when it names no path to check.
    init?(_ item: ChatItem) {
        switch item.kind {
        case let .assistantText(markdown) where markdown.contains("`"):
            source = .text(markdown)
        case let .toolCall(call) where Self.fileTools.contains(call.name) && !call.summary.isEmpty:
            source = .toolPath(call.summary)
        default:
            return nil
        }
        id = item.id
    }

    func resolve(with resolver: ChatFileLinkResolver) -> Result {
        switch source {
        case let .text(markdown):
            Result(id: id, kind: .text(ChatLinkedMarkdown.make(
                markdown, resolver: resolver, limit: Limits.chatLinkCandidates
            )))
        case let .toolPath(path):
            Result(id: id, kind: .tool(resolver.link(for: path)))
        }
    }
}

import Foundation

/// An OSC 8 hyperlink (Egmont Koblinger's spec, TE-SEQ-31): the target URI and the optional `id=` that lets
/// separate runs of cells form one link. Both hold only printable ASCII (0x21–0x7E), checked when the link is
/// stored. Cells refer to a link by `TerminalCell.linkID`; `TerminalScreen.hyperlink(for:)` resolves it.
public struct TerminalHyperlink: Sendable, Equatable, Hashable {
    public let uri: String
    public let id: String?

    public init(uri: String, id: String?) {
        self.uri = uri
        self.id = id
    }
}

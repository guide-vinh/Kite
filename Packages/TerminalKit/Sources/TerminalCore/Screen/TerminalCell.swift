import Foundation

/// One cell of the screen grid (ADR 0031 D4, TE-SCR-01), 12 bytes.
///
/// `content` is a Unicode scalar value, or, when `isCluster` is set, an index into the owning row's cluster table
/// (base scalar + marks / ZWJ sequence). A wide tail's content is unused (blank). Read the characters through
/// `TerminalRow.characters(at:)`.
public struct TerminalCell: Sendable, Equatable {
    private enum Flag {
        /// No flag set.
        static let none: UInt8 = 0
        /// `content` is an index into the row's cluster table.
        static let cluster: UInt8 = 1
    }

    /// The scalar value, or the cluster index when `isCluster`.
    var content: UInt32
    /// Interned style; always the default (0) until T6.
    public internal(set) var styleID: UInt32
    /// Hyperlink; always none (0) until T7.
    public internal(set) var linkID: UInt16
    public internal(set) var width: TerminalCellWidth
    private var flags: UInt8

    /// The default style id.
    public static let defaultStyleID: UInt32 = 0
    /// The id meaning "no hyperlink".
    public static let noLinkID: UInt16 = 0
    /// The scalar of a blank cell.
    public static let blankScalar: Unicode.Scalar = " "

    /// A space with the default style.
    public static let blank = TerminalCell(scalar: blankScalar, width: .narrow)

    /// A cell holding one scalar, default style, no link.
    init(scalar: Unicode.Scalar, width: TerminalCellWidth) {
        content = scalar.value
        styleID = Self.defaultStyleID
        linkID = Self.noLinkID
        self.width = width
        flags = Flag.none
    }

    /// A cell whose characters are cluster `index` of its row.
    init(clusterIndex: Int, width: TerminalCellWidth) {
        content = UInt32(clusterIndex)
        styleID = Self.defaultStyleID
        linkID = Self.noLinkID
        self.width = width
        flags = Flag.cluster
    }

    /// True when the characters live in the row's cluster table.
    public var isCluster: Bool {
        flags & Flag.cluster != 0
    }

    /// The single scalar of a non-cluster cell (`nil` for a cluster).
    public var scalar: Unicode.Scalar? {
        isCluster ? nil : Unicode.Scalar(content)
    }

    /// The cluster index of a cluster cell (`nil` otherwise).
    var clusterIndex: Int? {
        isCluster ? Int(content) : nil
    }

    /// Replaces the characters with cluster `index` of the row, keeping width, style and link.
    mutating func setClusterIndex(_ index: Int) {
        content = UInt32(index)
        flags |= Flag.cluster
    }

    /// The tail half of a wide character.
    static let wideTail = TerminalCell(scalar: blankScalar, width: .wideTail)
}

import Foundation

/// Collects the cells and the local style and link tables of a `TerminalDisplayRow`.
struct TerminalDisplayRowBuilder {
    var row: TerminalRow
    private var styleIDs: [TerminalStyle: UInt32] = [.default: TerminalCell.defaultStyleID]
    private var linkIDs: [TerminalHyperlink: UInt16] = [:]

    init(columns: Int) {
        row = TerminalRow(columns: columns)
    }

    /// The local id of `style`, added when new.
    mutating func localID(of style: TerminalStyle) -> UInt32 {
        if let id = styleIDs[style] {
            return id
        }
        let id = UInt32(styleIDs.count)
        styleIDs[style] = id
        return id
    }

    /// The local id of `link`, added when new (ids start at 1; 0 means no link).
    mutating func localID(of link: TerminalHyperlink) -> UInt16 {
        if let id = linkIDs[link] {
            return id
        }
        let id = UInt16(truncatingIfNeeded: linkIDs.count + 1)
        linkIDs[link] = id
        return id
    }

    /// Writes one stored cell at `column`.
    mutating func write(
        _ scalars: [Unicode.Scalar],
        width: TerminalCellWidth,
        at column: Int,
        styleID: UInt32,
        linkID: UInt16
    ) {
        var cell: TerminalCell
        if case .wideHead = width, column + 1 >= row.columns {
            cell = TerminalCell(scalar: TerminalCell.blankScalar, width: .narrow)
        } else if scalars.count == 1, let scalar = scalars.first {
            cell = TerminalCell(scalar: scalar, width: width)
        } else {
            row.clusters.append(scalars)
            cell = TerminalCell(clusterIndex: row.clusters.count - 1, width: width)
        }
        cell.styleID = styleID
        cell.linkID = linkID
        row.cells[column] = cell
    }

    var styleTable: [UInt32: TerminalStyle] {
        Dictionary(uniqueKeysWithValues: styleIDs.map { ($1, $0) })
    }

    var linkTable: [UInt16: TerminalHyperlink] {
        Dictionary(uniqueKeysWithValues: linkIDs.map { ($1, $0) })
    }
}

import Foundation

/// A path to an image file printed in the terminal (G11, FR-TERM-100), found by `TerminalImagePathDetector`: the ways
/// it may be read, longest first, each with the cells it covers. Pure: nothing is resolved here; the first candidate
/// that names an existing image file wins (`TerminalImagePathResolver`).
public struct TerminalImagePath: Sendable, Equatable {
    /// One reading of the printed text: the path exactly as printed (`~/`, relative or absolute; never logged) and
    /// its cells, one half-open range per line in reading order.
    public struct Candidate: Sendable, Equatable {
        public let path: String
        public let cellRanges: [Range<TerminalTextPosition>]
        public let kind: Kind

        public init(path: String, cellRanges: [Range<TerminalTextPosition>], kind: Kind = .plain) {
            self.path = path
            self.cellRanges = cellRanges
            self.kind = kind
        }

        /// True when `position` is on one of the candidate's cells.
        public func covers(_ position: TerminalTextPosition) -> Bool {
            cellRanges.contains { range in
                range.lowerBound.line == position.line &&
                    (range.lowerBound.column ..< range.upperBound.column).contains(position.column)
            }
        }
    }

    /// How a candidate was read.
    public enum Kind: Sendable, Equatable {
        /// The text inside quotes, spaces included.
        case quoted
        /// The run joined back over spaces to a word starting with `/` or `~/`: a guess, kept only if it exists.
        case joined
        /// The run as printed, without spaces.
        case plain

        /// True when the text reads as a path on its own, so a click on it may say the file is missing (a joined
        /// guess that names nothing says nothing).
        public var isPrinted: Bool {
            self != .joined
        }
    }

    /// Longest first: the text inside quotes (spaces allowed), else the run joined back to an earlier word that
    /// starts with `/` or `~/` (spaces allowed), then the run as printed without spaces. Never empty.
    public let candidates: [Candidate]

    public init(candidates: [Candidate]) {
        self.candidates = candidates
    }

    /// The candidates covering `position`, in the same order; `nil` when none does.
    public func covering(_ position: TerminalTextPosition) -> TerminalImagePath? {
        let covering = candidates.filter { $0.covers(position) }
        return covering.isEmpty ? nil : TerminalImagePath(candidates: covering)
    }

    /// The printed paths to try, in order.
    public var paths: [String] {
        candidates.map(\.path)
    }
}

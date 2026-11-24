import CoreKit

/// The colours of a conflicted file's rows (UX2-42): a band and a gutter bar for the marker lines, our side and their
/// side, so the three read apart from each other and from added and removed lines.
public struct DiffConflictColors: Sendable, Equatable {
    public let markerBackground: TerminalColor
    public let oursBackground: TerminalColor
    public let theirsBackground: TerminalColor
    public let markerBar: TerminalColor
    public let oursBar: TerminalColor
    public let theirsBar: TerminalColor

    public init(
        markerBackground: TerminalColor,
        oursBackground: TerminalColor,
        theirsBackground: TerminalColor,
        markerBar: TerminalColor,
        oursBar: TerminalColor,
        theirsBar: TerminalColor
    ) {
        self.markerBackground = markerBackground
        self.oursBackground = oursBackground
        self.theirsBackground = theirsBackground
        self.markerBar = markerBar
        self.oursBar = oursBar
        self.theirsBar = theirsBar
    }
}

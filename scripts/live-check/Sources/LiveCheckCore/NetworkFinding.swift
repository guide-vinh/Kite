import Foundation

/// Sockets the run-wide network watch saw after one check (only samples with sockets, or unreadable ones, are
/// recorded), for the "Network" section of `results.md`. A finding fails nothing by itself.
public struct NetworkFinding: Sendable, Equatable {
    /// Check Y opens the confirmation of an external link and presses Cancel: its own path, named as such.
    public static let externalLinkCheckID = "Y"

    public let checkID: String
    public let reading: NetworkReading

    public init(checkID: String, reading: NetworkReading) {
        self.checkID = checkID
        self.reading = reading
    }

    public var isOnExternalLinkPath: Bool {
        checkID == Self.externalLinkCheckID
    }

    /// The `results.md` list item.
    public var markdown: String {
        let path = isOnExternalLinkPath ? "check Y's external-link Cancel path" : "outside check Y's Cancel path"
        return "- after **\(ResultLine.singleLine(checkID))** (\(path)): " + ResultLine.singleLine(reading.summary)
    }
}

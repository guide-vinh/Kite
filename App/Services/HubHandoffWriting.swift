import Foundation

/// Writes Send to Coordinator…'s handoff files into the hub's `handoffs` folder (G9). Never overwrites a file.
protocol HubHandoffWriting: Sendable {
    /// The first name for `created` and `project` (`HubHandoffFileName`) that no file in the hub's handoff folder has
    /// now. Reads only.
    func freeFile(in hub: URL, created: Date, project: String) async throws(HubHandoffError) -> URL
    /// Writes `text` (UTF-8) as `file`, creating the handoff folder when missing. Fails, writing nothing, when `file`
    /// exists by then.
    func write(_ text: String, to file: URL) async throws(HubHandoffError)
}

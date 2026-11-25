import Foundation
import Observation

/// One Send to Coordinator… sheet (G9): the file it will write and the line it will type, both fixed when the sheet
/// opens, so what the sheet shows is exactly what happens; only the note (and the changed files, once read) change
/// the file's text.
@MainActor
@Observable
final class HubHandoffDraft: Identifiable {
    let id = UUID()
    let session: HubHandoffSession
    /// The hub folder the coordinator runs in.
    let hub: URL
    /// The handoff file to write (free when the sheet opened; never overwritten).
    let file: URL
    /// The line typed into the coordinator's prompt, without Return (`HubHandoffPointer`).
    let line: String
    let created: Date
    /// The user's optional note, written at the end of the file.
    var note = ""
    /// The session's changed files; `.loading` until read.
    var changes: HubHandoffChanges = .loading
    /// Set once Send was clicked: a second click does nothing.
    var isSending = false

    init(session: HubHandoffSession, hub: URL, file: URL, line: String, created: Date) {
        self.session = session
        self.hub = hub
        self.file = file
        self.line = line
        self.created = created
    }

    /// The project the sheet shows in.
    var project: URL {
        session.target.project
    }

    /// The file's text as it will be written now.
    var fileText: String {
        HubHandoffDocument.text(session: session, changes: changes, note: note, created: created)
    }

    /// Send is enabled: the changed files are read and Send was not clicked yet.
    var canSend: Bool {
        !changes.isLoading && !isSending
    }
}

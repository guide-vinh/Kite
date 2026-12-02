import CoreKit
import Foundation

/// What the Chat view shows besides its items (CHATVIEW, design §2): the empty and error states. Items already shown
/// stay in `fileRemoved` (the view marks them); every other state but `showing` replaces the list.
enum ChatViewState: Equatable, Sendable {
    /// Not open (or closed): nothing is read.
    case closed
    /// Looking for the tab's session files.
    case locating
    /// The tab runs no local Claude Code (a shell, Codex, ssh): Chat has nothing to show.
    case notAgentTab
    /// No candidate config folder holds this process's pid record; the folders looked in, in order.
    case notFound(foldersSearched: [URL])
    /// The session was found but its transcript is not on disk: removed by Claude Code's retention, or saving is off.
    case transcriptMissing
    /// The transcript is open; items show (none yet while the first delta is read).
    case showing
    /// The transcript was deleted or renamed while open; the items read before stay.
    case fileRemoved
    /// The transcript could not be read.
    case failed(ChatTranscriptError)

    /// Whether the item list is shown in this state.
    var showsItems: Bool {
        switch self {
        case .showing, .fileRemoved:
            true
        default:
            false
        }
    }
}

import CoreKit
import Foundation
import os

/// What a `ChatViewModel` reads with (CHATVIEW), wired once in the composition root (`AppEnvironment+Chat`): a new
/// transcript reader per open view, the shared session locator, the image decoders and a file check for links.
struct ChatServices: Sendable {
    /// A reader of its own for each view model (one reader follows one file).
    let makeReader: @Sendable () -> any ChatTranscriptReading
    let locator: any ClaudeSessionLocating
    let imageData: any ImageDataDecoding
    let imageFiles: any ImageFileLoading
    /// Whether a regular file exists at a URL (links, agent-written images); called off the main actor.
    let isFile: @Sendable (URL) -> Bool
    /// The Copy button of code blocks.
    let pasteboard: any PasteboardWriting
    let logger: Logger
    /// The user's home folder: the states show paths under it with `~` (a render passes its invented home).
    var home: URL = FileManager.default.homeDirectoryForCurrentUser
}

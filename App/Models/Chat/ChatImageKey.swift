import CoreKit
import Foundation

/// Which image a chat thumbnail shows: one inside the transcript (by its reference) or a file the agent wrote.
enum ChatImageKey: Hashable, Sendable {
    case transcript(ChatImageRef)
    case file(URL)
}

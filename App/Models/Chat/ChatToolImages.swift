import CoreKit

/// The images a tool row shows (CHATVIEW, design §1 Images): the result's images from the transcript, else the image
/// file the call named (a file the agent wrote or read) when it exists under the session's folder. Pure.
enum ChatToolImages {
    static func keys(of call: ChatToolCall, link: ChatFileLink?) -> [ChatImageKey] {
        if !call.images.isEmpty {
            return call.images.map(ChatImageKey.transcript)
        }
        guard let link, ChatImageFileTypes.isImage(link.url) else {
            return []
        }
        return [.file(link.url)]
    }
}

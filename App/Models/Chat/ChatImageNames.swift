/// The name an image of a chat row shows in the image viewer's header: a file's name, or "Image 2" for one inside the
/// transcript. Pure.
enum ChatImageNames {
    static func name(of key: ChatImageKey, index: Int) -> String {
        switch key {
        case let .file(url):
            url.lastPathComponent
        case .transcript:
            ChatText.image(number: index + 1)
        }
    }
}

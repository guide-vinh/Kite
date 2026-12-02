/// Caps a text for a chat row: at most a number of lines or characters, saying whether it cut. Pure.
enum ChatTextCap {
    static func lines(_ text: String, max: Int) -> (text: String, isCut: Bool) {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        guard lines.count > max else {
            return (text, false)
        }
        return (lines.prefix(max).joined(separator: "\n"), true)
    }

    static func characters(_ text: String, max: Int) -> (text: String, isCut: Bool) {
        guard text.count > max else {
            return (text, false)
        }
        return (String(text.prefix(max)), true)
    }
}

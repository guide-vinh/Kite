/// Text helpers of the replay comparison.
enum ReplayText {
    private static let space: Character = " "

    static func trimmingTrailingSpaces(_ text: String) -> String {
        var trimmed = Substring(text)
        while trimmed.last == space {
            trimmed.removeLast()
        }
        return String(trimmed)
    }
}

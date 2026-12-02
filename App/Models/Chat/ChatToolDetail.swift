/// What an expanded tool row has read on demand (CHATVIEW): its whole input, and its whole result after "Show all".
struct ChatToolDetail: Equatable, Sendable {
    enum Content: Equatable, Sendable {
        case loading
        case loaded(text: String, isCut: Bool)
        case unavailable
    }

    var input: Content?
    var fullResult: Content?
}

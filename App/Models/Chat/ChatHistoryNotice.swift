/// The notice above the Chat view's first row when earlier items are not shown (CHATVIEW, design §2).
enum ChatHistoryNotice: Equatable, Sendable {
    /// The newest part is shown; the rest of the file is still being read.
    case loadingEarlier
    /// The file is larger than the reader's cap: only its last part is shown.
    case truncated
}

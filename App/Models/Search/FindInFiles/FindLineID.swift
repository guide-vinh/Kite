/// A Find in Files result line's identity in the list: its file and line number.
struct FindLineID: Hashable, Sendable {
    let path: String
    let line: Int
}

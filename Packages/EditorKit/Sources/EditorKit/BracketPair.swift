/// A matched bracket pair: the UTF-16 offsets of its opening and closing bracket (one unit each).
struct BracketPair: Sendable, Equatable {
    let open: Int
    let close: Int
}

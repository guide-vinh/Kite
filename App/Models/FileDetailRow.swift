/// One row of the Get Info card: which attribute it shows and its formatted value.
struct FileDetailRow: Sendable, Equatable {
    enum Key: Sendable, Equatable {
        case kind
        case size
        case modified
    }

    let key: Key
    let value: String
}

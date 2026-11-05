/// One change inside one line of a `LineBlock`: at UTF-16 `column` of line `line`, `removedLength` units are replaced
/// by `inserted` (Toggle Line Comment adds or removes a comment marker this way).
struct LineSplice: Equatable {
    let line: Int
    let column: Int
    let removedLength: Int
    let inserted: String
}

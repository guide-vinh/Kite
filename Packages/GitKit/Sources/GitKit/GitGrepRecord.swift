/// One matching line as printed by `git grep --null -n --column`.
struct GitGrepRecord: Sendable, Equatable {
    /// Path relative to the directory git ran in.
    let path: String
    /// 1-based line number.
    let line: Int
    /// 1-based **byte** offset of the first match in the line.
    let byteColumn: Int
    /// The line without `\n` and without a trailing `\r`; invalid UTF-8 is replaced (display only).
    let text: String
}

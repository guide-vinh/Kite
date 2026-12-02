/// Where a piece of content sits in a transcript file, so it can be read again on demand instead of being kept in
/// memory: the byte range of its line and the path of indexes to its content block (e.g. `[2]` is the line's third
/// block, `[2, 0]` the first block inside that block's `content`).
public struct ChatContentRef: Sendable, Equatable, Hashable {
    /// Byte offset of the line's first byte in the file.
    public let lineOffset: Int
    /// Length of the line in bytes, without its newline.
    public let lineLength: Int
    public let blockPath: [Int]

    public init(lineOffset: Int, lineLength: Int, blockPath: [Int]) {
        self.lineOffset = lineOffset
        self.lineLength = lineLength
        self.blockPath = blockPath
    }
}

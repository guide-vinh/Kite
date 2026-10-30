/// Constants for telling text files from binary ones.
enum TextFileSniffing {
    /// A NUL byte within this many leading bytes marks a file without a byte order mark as binary.
    static let sampleSize = 8 * 1024
    /// The byte that marks a file as binary when found in the sample.
    static let nulByte: UInt8 = 0
}

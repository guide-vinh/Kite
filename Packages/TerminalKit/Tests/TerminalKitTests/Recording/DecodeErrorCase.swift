import Testing

/// One malformed `.termrec` text and the error decoding it must throw.
struct DecodeErrorCase: Sendable, CustomTestStringConvertible {
    let name: String
    let text: String
    let error: TermRecordingError
    var testDescription: String {
        name
    }
}

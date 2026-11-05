import Foundation

/// An operating system command string. The payload is the raw bytes between `OSC` and its terminator; decoding it
/// is the interpreter's job (T7).
public struct OSCString: Sendable, Equatable {
    public var payload: [UInt8]
    public var terminator: StringTerminator

    public init(payload: [UInt8], terminator: StringTerminator) {
        self.payload = payload
        self.terminator = terminator
    }
}

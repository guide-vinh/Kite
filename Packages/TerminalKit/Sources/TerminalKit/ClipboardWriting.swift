/// Writes text to a clipboard. Used only for OSC 52 writes that the `ClipboardWritePolicy` allows.
@MainActor
public protocol ClipboardWriting {
    func write(_ text: String)
}

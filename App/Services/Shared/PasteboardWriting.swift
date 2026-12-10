/// Puts text on the clipboard ("Copy Path", "Copy Relative Path").
protocol PasteboardWriting: Sendable {
    @MainActor
    func write(_ string: String)
}

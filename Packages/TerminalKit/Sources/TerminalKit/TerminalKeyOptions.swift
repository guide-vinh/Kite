/// The Settings choices that open Kite terminal tabs read at each keystroke (AUDIT3 ST11): Option as Meta and scroll to
/// bottom on input. The composition root shares one instance between the Settings view model (which writes it) and the
/// session provider, whose grid views read it, so a change reaches every open tab at its next key.
@MainActor
public final class TerminalKeyOptions {
    /// Which Option key acts as Meta.
    public var optionAsMeta: KiteOptionAsMeta
    /// Whether typing returns a scrolled-up view to the bottom.
    public var scrollsToBottomOnInput: Bool

    public init(optionAsMeta: KiteOptionAsMeta, scrollsToBottomOnInput: Bool) {
        self.optionAsMeta = optionAsMeta
        self.scrollsToBottomOnInput = scrollsToBottomOnInput
    }
}

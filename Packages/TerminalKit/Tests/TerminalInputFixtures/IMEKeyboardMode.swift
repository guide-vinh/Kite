/// The keyboard modes of step 10's runs in which typed text is plain UTF-8.
public enum IMEKeyboardMode: String, CaseIterable, Sendable {
    /// No keyboard protocol pushed.
    case legacy
    /// After `CSI > 1 u` (kitty flags 1).
    case kitty1
    /// After `CSI > 5 u` (kitty flags 5).
    case kitty5
}

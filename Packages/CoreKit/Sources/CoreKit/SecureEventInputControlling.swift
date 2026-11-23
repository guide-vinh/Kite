/// macOS Secure Event Input (FR-TERM-88), the switch behind Terminal.app's "Secure Keyboard Entry": while it is on,
/// event taps (typing transforms, key loggers) neither see nor change the keys typed into this app.
///
/// The system API is counted and process-wide: every `enable()` needs exactly one `disable()`. Only one owner calls it
/// (`TerminalSecureInputCoordinator` in the App), so the calls stay balanced.
@MainActor
public protocol SecureEventInputControlling: AnyObject {
    /// Adds one to the process's secure input count (`EnableSecureEventInput`).
    func enable()
    /// Takes one from the process's secure input count (`DisableSecureEventInput`).
    func disable()
    /// Whether secure input is on for any process (`IsSecureEventInputEnabled`).
    var isEnabled: Bool { get }
}

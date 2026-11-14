import Foundation

/// Host-supplied settings of an emulator. TerminalCore reads nothing from the bundle or the system; everything that
/// depends on the app or the user comes in here.
public struct TerminalEmulatorConfiguration: Sendable, Equatable {
    /// The name and version XTVERSION answers with; `nil` → XTVERSION gets no reply.
    public var identity: TerminalIdentity?
    /// The theme colours OSC 10/11/12 queries are answered with.
    public var reportColors: TerminalReportColors
    /// OSC 52 clipboard writes; denied by default.
    public var clipboardWritePolicy: OSC52WritePolicy
    /// Host names that count as this machine for OSC 7 and `file` links, besides `""` and `localhost`.
    public var localHostNames: [String]
    /// The cursor style at power-on, after RIS and for DECSCUSR 0.
    public var defaultCursorStyle: ScreenCursorStyle
    /// The session's shell integration nonce (brief 49 fix round 2, N1); empty without Kite's shell integration.
    /// With one, the rows' `C` and `D` marks come only from OSC 633 marks signed with it, never from OSC 133.
    public var shellIntegrationNonce: String

    public init(
        identity: TerminalIdentity? = nil,
        reportColors: TerminalReportColors = TerminalReportColors(),
        clipboardWritePolicy: OSC52WritePolicy = .deny,
        localHostNames: [String] = [],
        defaultCursorStyle: ScreenCursorStyle = TerminalDefaults.cursorStyle,
        shellIntegrationNonce: String = ""
    ) {
        self.identity = identity
        self.reportColors = reportColors
        self.clipboardWritePolicy = clipboardWritePolicy
        self.localHostNames = localHostNames
        self.defaultCursorStyle = defaultCursorStyle
        self.shellIntegrationNonce = shellIntegrationNonce
    }
}

import Foundation

/// LC8: SwiftUI builds a window's Accessibility tree only once an assistive app asks for it, by setting
/// `AXEnhancedUserInterface` on the application element (what VoiceOver does; `LayoutElementCollector` sets it
/// in-process in the app's tests). Without it a project window showed only its window buttons to the harness. After
/// every launch and relaunch the harness sets it on the copy and reads it back; this is what it read.
public struct EnhancedUIReading: Sendable, Equatable {
    public static let attribute = "AXEnhancedUserInterface"

    public let pid: Int32
    /// The `AXError` of the set (AppKit answers `notImplemented` and still takes the value, LC8).
    public let setCode: Int32
    /// The `AXError` of the read back.
    public let readCode: Int32
    /// The value read back, `nil` when it was not a boolean.
    public let readBack: Bool?

    public init(pid: Int32, setCode: Int32, readCode: Int32, readBack: Bool?) {
        self.pid = pid
        self.setCode = setCode
        self.readCode = readCode
        self.readBack = readBack
    }

    /// On when the read back succeeded and says `true`, whatever the set answered.
    public var isOn: Bool {
        readCode == AXErrorText.success && readBack == true
    }

    public var logLine: String {
        let back = readCode == AXErrorText.success
            ? readBack.map { "\($0)" } ?? "not a boolean"
            : AXErrorText.name(readCode)
        let verdict = isOn ? "on" : "NOT on: SwiftUI may expose no tree to the checks"
        return "accessibility: \(Self.attribute) on pid \(pid): set \(AXErrorText.name(setCode)), read back \(back) "
            + "(\(verdict))"
    }
}

import Foundation
import Observation
import TerminalKit
import TerminalUI

/// The demo window's one terminal: a `TerminalSurface` on the package default provider with `DemoHost`, and the live
/// font size change (`TerminalSurface.apply(_:)`).
@MainActor
@Observable
final class DemoTerminal {
    let surface: TerminalSurface
    @ObservationIgnored let host: DemoHost
    /// Whether the terminal view has the keyboard.
    var isFocused = false

    /// The demo's strings (`Localizable.xcstrings`): this app's bundle, or the test bundle that compiles these files.
    static var bundle: Bundle {
        Bundle(for: DemoTerminal.self)
    }

    /// - Parameter workingDirectory: where the shell starts (the demo app: the home folder; tests: a temp folder).
    /// - Parameter engine: the terminal engine (the package default, Kite's own, unless given).
    init(workingDirectory: URL, engine: TerminalSurfaceEngine = .kite, host: DemoHost = DemoHost()) {
        self.host = host
        var configuration = TerminalEmbedConfiguration(
            loggerSubsystem: Self.bundle.bundleIdentifier ?? ProcessInfo.processInfo.processName,
            workingDirectory: workingDirectory
        )
        configuration.engine = engine
        configuration.program = Self.program
        surface = TerminalSurface(configuration: configuration, host: host)
    }

    var fontSize: Double {
        host.appearance.fontSize
    }

    var canMakeTextSmaller: Bool {
        fontSize > DemoLayout.fontSizeRange.lowerBound
    }

    var canMakeTextLarger: Bool {
        fontSize < DemoLayout.fontSizeRange.upperBound
    }

    /// Changes the font size by `steps` steps (negative: smaller), within the range, in the running session too.
    func changeFontSize(by steps: Int) {
        let size = (fontSize + Double(steps) * DemoLayout.fontSizeStep).clamped(to: DemoLayout.fontSizeRange)
        host.appearance.fontSize = size
        surface.apply(host.appearance)
    }

    /// `TERM_PROGRAM` from this bundle's name and version; `nil` without a name.
    private static var program: TerminalProgramIdentity? {
        let info = bundle.infoDictionary ?? [:]
        guard let name = info[kCFBundleNameKey as String] as? String, !name.isEmpty else {
            return nil
        }
        return TerminalProgramIdentity(name: name, version: info["CFBundleShortVersionString"] as? String ?? "")
    }
}

private extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}

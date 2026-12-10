import Carbon
import Foundation
import LiveCheckCore

/// BASICS3: selects a keyboard input source on the hosted runner. A mode of an input method (Vietnamese Telex) is
/// selectable only once its input method is enabled too, and the enabled source is a new object: the one found among
/// all installed sources refused the selection (-50, t04 in runs 48421111085 and 48441290855). So every source of the
/// same bundle is enabled, then the enabled source is fetched again and selected until it is the current one.
@MainActor
enum HostedInputSource {
    static let attempts = 10
    static let settle: Duration = .milliseconds(300)

    /// A line for the log: what was enabled and selected, and the input source now in use.
    static func select(_ id: String) async -> String {
        guard let installed = sources([kTISPropertyInputSourceID as String: id], all: true).first else {
            return "no input source \(id)"
        }
        var enabled: [OSStatus] = []
        if let bundle = property(installed, kTISPropertyBundleID) {
            enabled = sources([kTISPropertyBundleID as String: bundle], all: true).map { TISEnableInputSource($0) }
        } else {
            enabled = [TISEnableInputSource(installed)]
        }
        var selected: OSStatus = noErr
        for _ in 0 ..< attempts {
            if let source = sources([kTISPropertyInputSourceID as String: id], all: false).first {
                selected = TISSelectInputSource(source)
            }
            if current() == id {
                break
            }
            try? await Waiter.pause(settle) // A cancelled wait only ends the retries early; the line says the result.
        }
        return "enable \(enabled), select \(selected), current \(current() ?? "unknown")"
    }

    private static func sources(_ filter: [String: String], all: Bool) -> [TISInputSource] {
        TISCreateInputSourceList(filter as CFDictionary, all)?.takeRetainedValue() as? [TISInputSource] ?? []
    }

    private static func current() -> String? {
        TISCopyCurrentKeyboardInputSource().flatMap { property($0.takeRetainedValue(), kTISPropertyInputSourceID) }
    }

    private static func property(_ source: TISInputSource, _ key: CFString) -> String? {
        guard let pointer = TISGetInputSourceProperty(source, key) else { return nil }
        return Unmanaged<CFString>.fromOpaque(pointer).takeUnretainedValue() as String
    }
}

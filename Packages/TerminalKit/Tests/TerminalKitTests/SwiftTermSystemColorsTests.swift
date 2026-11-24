import AppKit
import CoreKit
@testable import TerminalKit
import Testing

/// TEMB Peer D: a SwiftTerm session without a theme follows the system appearance (`KiteTerminalView+SystemColors`):
/// light text on a dark background in dark mode, the reverse in light mode, again after each change; a theme applied
/// later wins and stays. SwiftTerm's own default was grey on black in both. The shell is never started.
@MainActor
struct SwiftTermSystemColorsTests {
    private static let darkLimit = 0.3
    private static let lightLimit = 0.7
    private static let windowSize = NSRect(x: 0, y: 0, width: 320, height: 160)

    @Test func withoutAThemeTheColorsFollowTheAppearance() throws {
        let (session, window) = try Self.hostedSession()
        defer { window.close() }
        let view = session.terminalView
        window.appearance = NSAppearance(named: .darkAqua)
        #expect(try Self.brightness(view.nativeBackgroundColor) < Self.darkLimit)
        #expect(try Self.brightness(view.nativeForegroundColor) > Self.lightLimit)
        #expect(try Self.brightness(Self.layerBackground(of: view)) < Self.darkLimit)
        window.appearance = NSAppearance(named: .aqua)
        #expect(try Self.brightness(view.nativeBackgroundColor) > Self.lightLimit)
        #expect(try Self.brightness(view.nativeForegroundColor) < Self.darkLimit)
        #expect(try Self.brightness(Self.layerBackground(of: view)) > Self.lightLimit)
    }

    @Test func aThemeAppliedLaterStaysAcrossAppearanceChanges() throws {
        let (session, window) = try Self.hostedSession()
        defer { window.close() }
        window.appearance = NSAppearance(named: .aqua)
        let black = TerminalColor(rgb: 0x000000)
        let white = TerminalColor(rgb: 0xFFFFFF)
        let ansi = TerminalANSIPalette(
            black: black, red: black, green: black, yellow: black, blue: black, magenta: black, cyan: black,
            white: black, brightBlack: black, brightRed: black, brightGreen: black, brightYellow: black,
            brightBlue: black, brightMagenta: black, brightCyan: black, brightWhite: black
        )
        session.apply(theme: TerminalTheme(
            foreground: black, background: white, cursor: black, selection: white, ansi: ansi
        ))
        window.appearance = NSAppearance(named: .darkAqua)
        #expect(!session.terminalView.followsSystemColors)
        #expect(try Self.brightness(session.terminalView.nativeBackgroundColor) > Self.lightLimit)
    }

    /// A session without a theme, its view in a window of its own.
    private static func hostedSession() throws -> (SwiftTermSession, NSWindow) {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        let configuration = try TerminalTestSupport.isolatedConfiguration(directory: directory, shell: nil)
        let session = TerminalTestSupport.makeSession(configuration)
        let window = NSWindow(contentRect: windowSize, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = session.terminalView
        return (session, window)
    }

    private static func layerBackground(of view: NSView) throws -> NSColor {
        try #require(view.layer?.backgroundColor.flatMap(NSColor.init(cgColor:)))
    }

    private static func brightness(_ color: NSColor) throws -> Double {
        let srgb = try #require(color.usingColorSpace(.sRGB))
        return Double(srgb.redComponent + srgb.greenComponent + srgb.blueComponent) / 3
    }
}

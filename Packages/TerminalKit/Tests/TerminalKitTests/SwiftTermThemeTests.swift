import AppKit
import CoreKit
import Foundation
import SwiftTerm
@testable import TerminalKit
import Testing

/// Theme mapping and applying a theme to the SwiftTerm view (no process: bytes are fed into the emulator).
@MainActor
struct SwiftTermThemeTests {
    private static let foreground = TerminalColor(rgb: 0x111113)
    private static let background = TerminalColor(rgb: 0xF7F8FA)
    private static let cursor = TerminalColor(rgb: 0x1877D2)
    private static let selection = TerminalColor(rgb: 0x1877D2, alpha: 0.2)

    /// Slot `i` gets red = `0x10 * i + 1`, so every slot is distinct and recognisable in an OSC 4 reply.
    private static func palette() -> TerminalANSIPalette {
        let colors = (0 ..< 16).map { TerminalColor(rgb: UInt32(0x10 * $0 + 1) << 16 | 0x2233) }
        return TerminalANSIPalette(
            black: colors[0], red: colors[1], green: colors[2], yellow: colors[3],
            blue: colors[4], magenta: colors[5], cyan: colors[6], white: colors[7],
            brightBlack: colors[8], brightRed: colors[9], brightGreen: colors[10], brightYellow: colors[11],
            brightBlue: colors[12], brightMagenta: colors[13], brightCyan: colors[14], brightWhite: colors[15]
        )
    }

    private static func theme() -> TerminalTheme {
        TerminalTheme(
            foreground: foreground, background: background, cursor: cursor, selection: selection, ansi: palette()
        )
    }

    private func makeSession(theme: TerminalTheme?) throws -> SwiftTermSession {
        let base = try TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory,
            shell: TerminalTestSupport.systemShell()
        )
        let configuration = TerminalConfiguration(
            workingDirectory: base.workingDirectory,
            shellEnvironment: base.shellEnvironment,
            fontName: base.fontName,
            fontSize: base.fontSize,
            environmentOverrides: base.environmentOverrides,
            theme: theme
        )
        return TerminalTestSupport.makeSession(configuration)
    }

    private func components(_ color: NSColor) throws -> [Double] {
        let srgb = try #require(color.usingColorSpace(.sRGB))
        return [srgb.redComponent, srgb.greenComponent, srgb.blueComponent, srgb.alphaComponent].map(Double.init)
    }

    private func expect(_ color: NSColor, equals expected: TerminalColor) throws {
        let actual = try components(color)
        let wanted = [expected.red, expected.green, expected.blue, expected.alpha]
        for (lhs, rhs) in zip(actual, wanted) {
            #expect(abs(lhs - rhs) < 0.001)
        }
    }

    /// Asks the emulator for ANSI color `index` (OSC 4 query) and returns its reply.
    private func queryANSI(_ index: Int, of session: SwiftTermSession) -> String {
        let spy = SpyTerminalDelegate()
        session.delegateProxy.target = spy
        let query = [0x1B, UInt8(ascii: "]")] + Array("4;\(index);?".utf8) + [0x07]
        session.terminalView.feed(byteArray: query[...])
        return String(decoding: spy.sentBytes, as: UTF8.self)
    }

    @Test func mapsComponentsToAppKitAndSwiftTerm() throws {
        let color = TerminalColor(rgb: 0x1877D2, alpha: 0.2)
        try expect(TerminalThemeMapping.nsColor(color), equals: color)
        let swiftTerm = TerminalThemeMapping.swiftTermColor(TerminalColor(rgb: 0xFF8000))
        #expect(swiftTerm.red == UInt16.max)
        #expect(swiftTerm.green == 0x8080)
        #expect(swiftTerm.blue == 0)
        #expect(TerminalThemeMapping.swiftTermPalette(Self.palette()).count == 16)
    }

    @Test func themeFromConfigurationIsInstalledAtCreation() throws {
        let session = try makeSession(theme: Self.theme())
        let view = session.terminalView
        try expect(view.nativeForegroundColor, equals: Self.foreground)
        try expect(view.nativeBackgroundColor, equals: Self.background)
        try expect(view.caretColor, equals: Self.cursor)
        try expect(view.caretTextColor ?? .clear, equals: Self.background)
        try expect(view.selectedTextBackgroundColor, equals: Self.selection)
        try expect(view.selectedTextForegroundColor, equals: Self.foreground)
        #expect(queryANSI(1, of: session).contains("4;1;rgb:1111/2222/3333"))
        #expect(queryANSI(15, of: session).contains("4;15;rgb:f1f1/2222/3333"))
    }

    @Test func applyThemeChangesTheViewColors() throws {
        let session = try makeSession(theme: nil)
        let before = queryANSI(1, of: session)
        #expect(!before.contains("rgb:1111/2222/3333"))
        session.apply(theme: Self.theme())
        try expect(session.terminalView.nativeForegroundColor, equals: Self.foreground)
        try expect(session.terminalView.nativeBackgroundColor, equals: Self.background)
        try expect(session.terminalView.caretColor, equals: Self.cursor)
        #expect(queryANSI(1, of: session).contains("4;1;rgb:1111/2222/3333"))
    }
}

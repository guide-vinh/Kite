import AppKit
import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// `apply(fontName:size:)` replaces the font of a live session's view (no process needed), keeps the symbol cascade,
/// and falls back to the monospaced system font for a font that is not installed.
@MainActor
struct SwiftTermFontTests {
    private static let initialSize: Double = 13
    private static let newSize: Double = 17

    private func makeSession() throws -> SwiftTermSession {
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory,
            shell: TerminalTestSupport.systemShell()
        )
        return TerminalTestSupport.makeSession(configuration)
    }

    /// An installed fixed-pitch font that is not the monospaced system font (read from the host, never a literal).
    private func installedFixedPitchFont() throws -> NSFont {
        let systemFamily = NSFont.monospacedSystemFont(ofSize: CGFloat(Self.newSize), weight: .regular).familyName
        let names = NSFontManager.shared.availableFontNames(with: .fixedPitchFontMask) ?? []
        let font = names.lazy
            .compactMap { NSFont(name: $0, size: CGFloat(Self.newSize)) }
            .first { $0.familyName != systemFamily }
        return try #require(font, "The host has no fixed-pitch font besides the system one")
    }

    private static func cascadeNames(of font: NSFont) -> [String] {
        let list = font.fontDescriptor.object(forKey: .cascadeList) as? [NSFontDescriptor] ?? []
        return list.compactMap { $0.object(forKey: .name) as? String }
    }

    @Test func applyingAFontChangesTheViewsFontAndSize() throws {
        let session = try makeSession()
        let wanted = try installedFixedPitchFont()
        #expect(session.terminalView.font.familyName != wanted.familyName)

        session.apply(fontName: wanted.fontName, size: Self.newSize)

        #expect(session.terminalView.font.fontName == wanted.fontName)
        #expect(session.terminalView.font.pointSize == CGFloat(Self.newSize))
    }

    @Test func appliedFontKeepsTheSymbolCascade() throws {
        let session = try makeSession()
        let wanted = try installedFixedPitchFont()
        session.apply(fontName: wanted.fontName, size: Self.newSize)
        let installed = TerminalKitDefaults.fallbackFontNames.filter {
            NSFont(name: $0, size: CGFloat(Self.newSize)) != nil
        }
        #expect(Self.cascadeNames(of: session.terminalView.font) == installed)
    }

    @Test func unknownFontNameFallsBackToTheMonospacedSystemFont() throws {
        let session = try makeSession()
        let wanted = try installedFixedPitchFont()
        session.apply(fontName: wanted.fontName, size: Self.initialSize)

        session.apply(fontName: TerminalTestSupport.missingFontName, size: Self.newSize)

        let system = NSFont.monospacedSystemFont(ofSize: CGFloat(Self.newSize), weight: .regular)
        #expect(session.terminalView.font.familyName == system.familyName)
        #expect(session.terminalView.font.pointSize == CGFloat(Self.newSize))
    }
}

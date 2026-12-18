import AppKit
@testable import Kite
import Testing

/// The one file-type → SF Symbol table of the tree, the Changes list and the editor tabs (Floating Glass spec §7).
struct FileTypeSymbolTests {
    /// Every symbol of the table is a real SF Symbol on this system (no custom or misspelled names).
    @Test(arguments: FileTypeSymbol.allCases)
    func everySymbolIsARealSFSymbol(symbol: FileTypeSymbol) {
        #expect(NSImage(systemSymbolName: symbol.symbolName, accessibilityDescription: nil) != nil, "\(symbol)")
    }

    @Test(arguments: [
        ("Main.swift", FileTypeSymbol.swift),
        ("Badge.SWIFT", .swift),
        ("index.ts", .sourceCode),
        ("main.c", .sourceCode),
        ("page.html", .sourceCode),
        ("site.scss", .styleSheet),
        ("package.json", .structuredData),
        ("build.sh", .script),
        ("Makefile", .script),
        ("Info.plist", .table),
        ("data.csv", .table),
        ("Kite.entitlements", .entitlements),
        ("Debug.xcconfig", .configuration),
        ("README.md", .text),
        ("project.yml", .text),
        ("notes.txt", .text),
        ("manual.pdf", .richText),
        ("Localizable.xcstrings", .strings),
        ("icon.png", .image),
        ("intro.mov", .video),
        ("ping.wav", .audio),
        ("release.tar.gz", .archive),
        ("Package.resolved", .lockFile),
        ("yarn.lock", .lockFile),
        ("LICENSE", .other),
        (".gitignore", .other),
        ("binary.bin", .other),
    ])
    func filesMapByNameThenExtension(name: String, expected: FileTypeSymbol) {
        #expect(FileTypeSymbol.file(named: name) == expected)
    }

    /// Spec §7's named rows: `swift`, `doc.text` for text / Markdown / YAML, `doc` otherwise, `folder.fill`.
    @Test func specSymbols() {
        #expect(FileTypeSymbol.swift.symbolName == "swift")
        #expect(FileTypeSymbol.text.symbolName == "doc.text")
        #expect(FileTypeSymbol.other.symbolName == "doc")
        #expect(FileTypeSymbol.folder.symbolName == "folder.fill")
    }

    /// Links to files first (FIXBASICS: a link to a folder is a folder), then packages, then folders, then the file
    /// table.
    @Test func treeItemsPreferLinkThenPackageThenFolder() {
        let item = FileTypeSymbol.item
        #expect(item("Sources", true, false, true) == .folder)
        #expect(item("main.swift", false, false, true) == .symlink)
        #expect(item("Kite.xcodeproj", true, true, false) == .package)
        #expect(item("Sources", true, false, false) == .folder)
        #expect(item("main.swift", false, false, false) == .swift)
    }

    /// Tint roles: accent folders, code-tinted source files, everything else secondary.
    @Test func tintRoles() {
        #expect(FileTypeSymbol.folder.tint == .folder)
        #expect(FileTypeSymbol.swift.tint == .code)
        #expect(FileTypeSymbol.sourceCode.tint == .code)
        for symbol in FileTypeSymbol.allCases where ![.folder, .swift, .sourceCode].contains(symbol) {
            #expect(symbol.tint == .neutral, "\(symbol)")
        }
        #expect(FileSymbolTint.folder.asset == .accentColor)
        #expect(FileSymbolTint.code.asset == .syntaxString)
        #expect(FileSymbolTint.neutral.asset == .secondaryLabel)
    }

    /// Every extension maps to exactly one symbol (the groups do not overlap).
    @Test func extensionTableHasNoCaseCollisions() {
        let keys = FileTypeSymbol.byExtension.keys
        #expect(keys.allSatisfy { $0 == $0.lowercased() })
        #expect(!keys.contains(""))
    }
}

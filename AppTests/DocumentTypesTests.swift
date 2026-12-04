import Foundation
import Testing
import UniformTypeIdentifiers

/// The built Info.plist's document types (ADR 2026-12-04-document-types, project.yml): Kite is offered in Finder's
/// "Open With" for text and source files as an editor ranked Alternate, and never claims a default.
struct DocumentTypesTests {
    private static let typesKey = "CFBundleDocumentTypes"
    private static let rankKey = "LSHandlerRank"
    private static let roleKey = "CFBundleTypeRole"
    private static let contentTypesKey = "LSItemContentTypes"
    private static let extensionsKey = "CFBundleTypeExtensions"
    private static let alternate = "Alternate"
    private static let editor = "Editor"
    /// The ranks that would take a default from another app.
    private static let defaultRanks: Set<String> = ["Owner", "Default"]

    /// Names whose type must be covered: the PO's request (.js .json .xml .md) and the other common text types.
    private static let fileNames = [
        "app.js", "module.mjs", "common.cjs", "data.json", "layout.xml", "README.md", "notes.markdown",
        "index.ts", "view.tsx", "page.jsx", "config.yaml", "config.yml", "Cargo.toml", "Info.plist", "tool.py",
        "main.swift", "build.sh", "notes.txt", "main.c", "lib.rs", "server.go", "App.kt", "index.html", "site.css",
    ]

    private var documentTypes: [[String: Any]] {
        Bundle.main.infoDictionary?[Self.typesKey] as? [[String: Any]] ?? []
    }

    private var alternateEditorTypes: [[String: Any]] {
        documentTypes.filter {
            $0[Self.rankKey] as? String == Self.alternate && $0[Self.roleKey] as? String == Self.editor
        }
    }

    @Test func noDocumentTypeClaimsADefault() {
        #expect(!documentTypes.isEmpty, "the test host is Kite.app")
        for type in documentTypes {
            let rank = type[Self.rankKey] as? String
            #expect(rank != nil && !Self.defaultRanks.contains(rank ?? ""), "rank \(rank ?? "missing")")
        }
    }

    /// Audit 0.1.10 D7: every entry is Alternate (listed in Open With, never taking a default from another app) or
    /// None (Dock drop and `open -a` only); the extension-only entry (.go, .rs, .kt, …) is Alternate like the others.
    @Test func everyEntryIsAlternateOrNoneAndTheExtensionEntryAlternate() {
        let none = "None"
        for type in documentTypes {
            let rank = type[Self.rankKey] as? String
            #expect(rank == Self.alternate || rank == none, "\(type["CFBundleTypeName"] ?? "?"): \(rank ?? "missing")")
        }
        let byExtension = documentTypes.filter { $0[Self.extensionsKey] != nil }
        #expect(!byExtension.isEmpty)
        for type in byExtension {
            #expect(type[Self.rankKey] as? String == Self.alternate)
            #expect(type[Self.contentTypesKey] == nil, "no content types, so the extensions apply")
            let extensions = type[Self.extensionsKey] as? [String] ?? []
            #expect(Set(["go", "rs", "kt"]).isSubset(of: Set(extensions)))
        }
    }

    @Test func theRequestedTypesAreListedAsAlternateEditor() {
        let listed = Set(alternateEditorTypes.flatMap { $0[Self.contentTypesKey] as? [String] ?? [] })
        let requested: Set = [
            "com.netscape.javascript-source", "public.json", "public.xml", "net.daringfireball.markdown",
            "public.plain-text", "public.source-code",
        ]
        #expect(requested.isSubset(of: listed), "missing: \(requested.subtracting(listed).sorted())")
    }

    /// Every sample name resolves (on this system) to a type conforming to a listed one, or its extension is claimed.
    @Test(arguments: fileNames)
    func aCommonTextFileIsCovered(name: String) throws {
        let fileExtension = (name as NSString).pathExtension
        let types = alternateEditorTypes
        let listed = types.flatMap { $0[Self.contentTypesKey] as? [String] ?? [] }.compactMap(UTType.init)
        let extensions = Set(types.flatMap { $0[Self.extensionsKey] as? [String] ?? [] })
        let resolved = try #require(UTType(filenameExtension: fileExtension))
        let covered = extensions.contains(fileExtension) || listed.contains { resolved.conforms(to: $0) }
        #expect(covered, "\(name) resolves to \(resolved.identifier)")
    }
}

import AppKit
@testable import Kite
import TerminalKit
import Testing
import UniformTypeIdentifiers

/// Step 50 W2 and A10, App side: a file tree row drags its file URL (what a terminal types the path of), and the
/// terminal identity comes from the bundle's own Info.plist.
@MainActor
struct TerminalTransferAppTests {
    @Test func treeRowDragCarriesTheFileURL() async throws {
        let url = URL(filePath: "/tmp/Kite Project/Sources/Tài liệu.swift")
        let provider = FileTreeDragItem.provider(for: url)
        #expect(provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier))
        let loaded: URL? = try await withCheckedThrowingContinuation { continuation in
            _ = provider.loadObject(ofClass: URL.self) { value, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: value)
                }
            }
        }
        #expect(loaded == url)
    }

    @Test func identityComesFromTheBundle() throws {
        let identity = try #require(TerminalProgramIdentity(bundle: .main))
        let info = try #require(Bundle.main.infoDictionary)
        #expect(identity.name == info[kCFBundleNameKey as String] as? String)
        #expect(identity.name == "Kite")
        #expect(identity.version == info["CFBundleShortVersionString"] as? String)
        #expect(!identity.version.isEmpty)
    }

    @Test func bundleWithoutANameGivesNoIdentity() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "kite-identity-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let bundle = try #require(Bundle(url: directory))
        #expect(TerminalProgramIdentity(bundle: bundle) == nil)
    }
}

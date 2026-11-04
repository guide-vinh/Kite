import Foundation
@testable import Kite
import Testing
import UniformTypeIdentifiers

/// The rail's drag payload (brief 28b fix round 2): a system-declared type, so no Info.plist import is needed.
struct ProjectRailDragItemTests {
    @Test func usesTheSystemDeclaredPlainTextType() {
        #expect(ProjectRailDragItem.type == .utf8PlainText)
        #expect(ProjectRailDragItem.type.isDeclared)
        #expect(!ProjectRailDragItem.type.isDynamic)
    }

    @Test func providerCarriesTheProjectsPathKey() async throws {
        let url = URL(filePath: "/projects/My Kite", directoryHint: .isDirectory)
        let provider = ProjectRailDragItem.provider(for: url)
        #expect(provider.registeredTypeIdentifiers == [UTType.utf8PlainText.identifier])
        #expect(provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier))
        let data: Data = try await withCheckedThrowingContinuation { continuation in
            _ = provider.loadDataRepresentation(forTypeIdentifier: UTType.utf8PlainText.identifier) { data, error in
                if let data {
                    continuation.resume(returning: data)
                } else {
                    continuation.resume(throwing: error ?? CocoaError(.fileReadUnknown))
                }
            }
        }
        #expect(String(decoding: data, as: UTF8.self) == ProjectAvatarColor.pathKey(of: url))
    }
}

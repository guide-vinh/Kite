import Foundation
@testable import Kite
import Testing

/// Step 52 follow-up: whether a folder may be the coordinator's hub. The pure decision over every combination, the
/// disk inspector over temp folders, where the picker opens, and the new strings in both languages.
struct CoordinatorHubFolderStateTests {
    typealias Facts = CoordinatorHubFolderState.Facts

    @Test(arguments: [
        (Facts(isFolder: true, hasHubMarker: true, hasInstructions: true), CoordinatorHubFolderState.hub),
        (Facts(isFolder: true, hasHubMarker: true, hasInstructions: false), .hub),
        (Facts(isFolder: true, hasHubMarker: false, hasInstructions: true), .projectNotHub),
        (Facts(isFolder: true, hasHubMarker: false, hasInstructions: false), .emptyCanBecomeHub),
        (Facts(isFolder: false, hasHubMarker: false, hasInstructions: false), .missing),
        (Facts(isFolder: false, hasHubMarker: true, hasInstructions: true), .missing),
    ])
    func theDecision(facts: Facts, expected: CoordinatorHubFolderState) {
        #expect(CoordinatorHubFolderState(facts) == expected)
    }

    @Test func theMarkerIsTheTemplatesSkill() {
        #expect(CoordinatorHubFolderState.markerPath == ".claude/skills/agent-tong/SKILL.md")
    }

    @Test func theInspectorReadsTempFolders() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "kite-hub-state-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) } // Cleanup only; a leftover temp folder is harmless.
        let empty = try Self.folder("Empty", in: root)
        let project = try Self.folder("Messenger project", in: root)
        try Self.write(CoordinatorHub.instructionsFileName, in: project)
        try Self.write("projects.md", in: empty)
        let hub = try Self.folder("Hub", in: root)
        try Self.write(CoordinatorHub.instructionsFileName, in: hub)
        try Self.write(CoordinatorHubFolderState.markerPath, in: hub)
        let fakeMarker = try Self.folder("Marker is a folder", in: root)
        try Self.write(CoordinatorHub.instructionsFileName, in: fakeMarker)
        _ = try Self.folder(CoordinatorHubFolderState.markerPath, in: fakeMarker)
        let file = root.appending(path: "plain-file")
        try Data().write(to: file)
        let inspector = FileManagerCoordinatorHubFolderInspector()
        #expect(await inspector.state(of: hub) == .hub)
        #expect(await inspector.state(of: empty) == .emptyCanBecomeHub)
        #expect(await inspector.state(of: project) == .projectNotHub)
        #expect(await inspector.state(of: fakeMarker) == .projectNotHub)
        #expect(await inspector.state(of: file) == .missing)
        #expect(await inspector.state(of: root.appending(path: "gone")) == .missing)
    }

    @Test func thePickerOpensBesideTheCurrentProject() {
        let project = URL(filePath: "/work/Messenger", directoryHint: .isDirectory)
        #expect(CoordinatorHub.pickerStartingDirectory(currentProject: project)?
            .path(percentEncoded: false) == "/work/")
        #expect(CoordinatorHub.pickerStartingDirectory(currentProject: nil) == nil)
    }

    @Test func theNewStringsReadInBothLanguages() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let keys = [
            "coordinator.notHub.title", "coordinator.notHub.message", "coordinator.notHub.chooseAnother",
            "coordinator.notHub.cancel", "panel.coordinatorFolder.message",
        ]
        for key in keys {
            let en = english.localizedString(forKey: key, value: nil, table: nil)
            let vi = vietnamese.localizedString(forKey: key, value: nil, table: nil)
            #expect(en != key && vi != key && en != vi, "\(key)")
        }
        #expect(vietnamese.localizedString(forKey: "panel.coordinatorFolder.message", value: nil, table: nil)
            .contains("không phải thư mục project"))
    }

    private static func folder(_ name: String, in root: URL) throws -> URL {
        let url = root.appending(path: name, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private static func write(_ relativePath: String, in folder: URL) throws {
        let url = folder.appending(path: relativePath, directoryHint: .notDirectory)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("x".utf8).write(to: url)
    }
}

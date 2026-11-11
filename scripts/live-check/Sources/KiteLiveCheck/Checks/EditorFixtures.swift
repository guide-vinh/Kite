import Foundation
import LiveCheckCore

/// Puts the editor-group checks' fixture files back as the harness made them (`FixtureContents`), so each check
/// starts from the fixture set and leaves it as it found it. Writes only under the agent's fixture folder.
@MainActor
struct EditorFixtures {
    let context: CheckContext

    var sampleSwift: URL {
        context.fixture("\(FixtureContents.editorSample)/\(FixtureContents.sampleSwiftFile)")
    }

    var readme: URL {
        context.fixture("\(FixtureContents.editorSample)/\(FixtureContents.readmeFile)")
    }

    var aheadNotes: URL {
        context.fixture("\(FixtureContents.aheadRepo)/\(FixtureContents.notesFile)")
    }

    /// The committed text of `ahead/README.md`.
    static let aheadNotesText = FixtureContents.notesText + FixtureContents.aheadAppend

    func restoreEditorSample() throws {
        try write(FixtureContents.sampleSwift, to: sampleSwift)
        try write(FixtureContents.readme, to: readme)
    }

    func restoreAhead() throws {
        try write(Self.aheadNotesText, to: aheadNotes)
    }

    func write(_ text: String, to url: URL) throws {
        guard FixturePathPolicy.isFixture(url, paths: context.paths) else {
            throw EditorCheckError.notAFixture(url.path)
        }
        try Data(text.utf8).write(to: url, options: .atomic)
    }

    func read(_ url: URL) throws -> String {
        try String(contentsOf: url, encoding: .utf8)
    }
}

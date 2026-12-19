import Foundation
import LiveCheckCore
import Testing

/// The drag steps' targets (TREEMOVE B3a added `(composer)`), and every drag line of the audit3 step files.
struct RowDragTargetTests {
    @Test func namesInParenthesesAreKnownOnlyWhenTheStepsResolveThem() {
        for name in ["(composer)", "(terminal)", "(editor)", "(tabs)", "(empty)", "(window)", "(pane 1)", "(strip 2)"] {
            #expect(RowDragTarget.isKnown(name), "\(name)")
        }
        for name in ["(chat)", "(pane 0)", "(pane x)", "(strip)", "(composer", ""] {
            #expect(!RowDragTarget.isKnown(name), "\(name)")
        }
        #expect(RowDragTarget.isKnown("t17.txt"), "a row by its name")
    }

    @Test func theTargetOfADragLine() {
        #expect(RowDragTarget.target(ofStep: "rowdrag 300 pb.png -> (composer)") == "(composer)")
        #expect(RowDragTarget.target(ofStep: "rowdrag-straight 500 t14.txt -> t17.txt") == "t17.txt")
        #expect(RowDragTarget.target(ofStep: "dropfiles 900 a.txt;b.txt -> (pane 2)") == "(pane 2)")
        #expect(RowDragTarget.target(ofStep: "rowout t20.txt") == nil)
    }

    /// A misspelt target would only show on a hosted runner, as a row that could not start.
    @Test func everyDragLineOfTheStepFilesHasAKnownTarget() throws {
        let steps = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: "audit3/steps")
        let files = try #require(FileManager.default.enumerator(at: steps, includingPropertiesForKeys: nil))
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "steps" }
        #expect(!files.isEmpty)
        var lines = 0
        for file in files {
            for line in try String(contentsOf: file, encoding: .utf8).split(separator: "\n") {
                guard let target = RowDragTarget.target(ofStep: String(line)) else { continue }
                lines += 1
                #expect(RowDragTarget.isKnown(target), "\(file.lastPathComponent): \(line)")
            }
        }
        #expect(lines > 0)
    }
}

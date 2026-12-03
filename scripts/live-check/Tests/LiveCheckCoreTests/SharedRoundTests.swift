import CoreGraphics
import Foundation
import LiveCheckCore
import Testing

/// Brief LC1-p6: launch arguments, the project-window title rule, the PID-posted drag path and the verdict notes.
struct SharedRoundTests {
    @Test func everyLaunchAsksForEnglishFirst() {
        let english = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        let terms = TermsPreAcceptance.arguments
        #expect(LaunchArguments.build(appearance: .light) == english + terms)
        #expect(LaunchArguments.build(appearance: .dark) == english + ["-AppleInterfaceStyle", "Dark"] + terms)
        #expect(LaunchArguments.build(appearance: .dark, extra: ["-x", "1"])
            == english + ["-AppleInterfaceStyle", "Dark"] + terms + ["-x", "1"])
    }

    /// Brief LC1-p7: Vietnamese replaces the English pair for one launch; English stays the default.
    @Test func aLaunchMayAskForVietnameseInsteadOfEnglish() {
        let vietnamese = ["-AppleLanguages", "(vi)", "-AppleLocale", "vi_VN"]
        let terms = TermsPreAcceptance.arguments
        #expect(LaunchArguments.build(appearance: .light, language: .vietnamese) == vietnamese + terms)
        #expect(LaunchArguments.build(appearance: .dark, language: .vietnamese, extra: ["-x", "1"])
            == vietnamese + ["-AppleInterfaceStyle", "Dark"] + terms + ["-x", "1"])
        #expect(LaunchArguments.build(appearance: .light, language: .english) == LaunchArguments.englishUI + terms)
        #expect(!LaunchArguments.build(appearance: .light, language: .vietnamese).contains("(en)"))
    }

    /// TERMS: every launch pre-accepts the Terms & Conditions in the argument domain (JSON data, as the app's settings
    /// store reads it), unless a check of the launch dialog leaves it out.
    @Test func everyLaunchPreAcceptsTheTermsUnlessAsked() throws {
        let terms = TermsPreAcceptance.arguments
        #expect(terms.first == "-terms.acceptedVersion")
        let literal = try #require(terms.last)
        #expect(literal.hasPrefix("<") && literal.hasSuffix(">"))
        let hex = Array(literal.dropFirst().dropLast())
        let bytes = stride(from: 0, to: hex.count, by: 2).compactMap { UInt8(String(hex[$0 ..< $0 + 2]), radix: 16) }
        let value = try JSONDecoder().decode(Int.self, from: Data(bytes))
        #expect(value == TermsPreAcceptance.acceptedVersion)
        #expect(!LaunchArguments.build(appearance: .light, acceptsTerms: false).contains("-terms.acceptedVersion"))
    }

    @Test func projectWindowTitleAcceptsAnOpenFile() {
        #expect(ProjectWindowTitle.shows("p1", project: "p1"))
        #expect(ProjectWindowTitle.shows("Sample.swift — editor-sample", project: "editor-sample"))
        #expect(!ProjectWindowTitle.shows("p10", project: "p1"))
        #expect(!ProjectWindowTitle.shows("README.md — p10", project: "p1"))
        #expect(!ProjectWindowTitle.shows("Settings", project: "p1"))
        #expect(!ProjectWindowTitle.shows(nil, project: "p1"))
    }

    @Test func dragIsDownStepsDraggedThenUp() {
        let events = DragPath.events(from: CGPoint(x: 10, y: 400), to: CGPoint(x: 10, y: 100), steps: 3)
        #expect(events.map(\.phase) == [.down, .dragged, .dragged, .dragged, .up])
        #expect(events.first?.point == CGPoint(x: 10, y: 400))
        #expect(events.map(\.point.y) == [400, 300, 200, 100, 100])
        #expect(events.allSatisfy { $0.point.x == 10 })
        #expect(DragPath.events(from: .zero, to: CGPoint(x: 4, y: 0), steps: 0).map(\.phase) == [.down, .dragged, .up])
    }

    @Test func editorNotesAreReportedButNeverAPassOrAPersonPart() {
        var verdict = EditorVerdict()
        verdict.note("light: texts partly outside their window: \"Commit\"")
        #expect(verdict.outcome == .fail("nothing was checked | noted: light: texts partly outside their window: "
                + "\"Commit\""))
        verdict.expect(true, "Extra Large selected")
        guard case let .pass(text) = verdict.outcome else {
            Issue.record("expected a pass: a note does not make the check needs-a-person")
            return
        }
        #expect(text.contains("checked: Extra Large selected") && text.contains("noted: light"))
    }
}

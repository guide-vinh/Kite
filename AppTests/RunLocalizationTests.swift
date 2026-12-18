import CoreKit
import Foundation
@testable import Kite
import Testing

/// The Run segment's strings (step 47): every key of the `Run` table in English and Vietnamese, formats keep their
/// arguments, and the composed texts resolve in Vietnamese.
@MainActor
struct RunLocalizationTests {
    private static let keys: Set<String> = [
        "run.group.make", "run.group.scripts", "run.group.swift",
        "run.problem.severity.error", "run.problem.severity.note", "run.problem.severity.warning",
        "run.problem.unresolved.missing", "run.problem.unresolved.notAFile", "run.problem.unresolved.outsideProject",
        "run.problems.counts %lld %lld", "run.problems.needsIntegration", "run.problems.noRun", "run.problems.none",
        "run.problems.stop",
        "run.problems.omitted %lld", "run.problems.readOutput", "run.problems.reading", "run.problems.runAgain",
        "run.problems.title", "run.state.ended", "run.state.failed %lld", "run.state.readFromOutput",
        "run.state.running", "run.state.succeeded", "run.task.run.help %@", "run.tasks.empty", "run.tasks.loading",
        "run.tasks.refresh", "run.tasks.title",
    ]

    private func table(for language: String) throws -> [String: String] {
        let path = try #require(Bundle.main.path(
            forResource: "Run", ofType: "strings", inDirectory: nil, forLocalization: language
        ))
        return try #require(NSDictionary(contentsOfFile: path) as? [String: String])
    }

    @Test(arguments: ["en", "vi"])
    func everyKeyHasAValue(language: String) throws {
        let table = try table(for: language)
        #expect(Set(table.keys) == Self.keys)
        for (key, value) in table {
            #expect(!value.isEmpty && value != key, "\(language) \(key)")
            #expect(value.contains("%") == key.contains("%"), "\(language) \(key)")
        }
    }

    @Test func composedTextsResolveInVietnamese() throws {
        let bundle = try LocalizationBundle.bundle(for: "vi")
        let locale = Locale(identifier: "vi")
        #expect(RunText.state(.failed(exitStatus: 2), bundle: bundle, locale: locale) == "Thất bại (mã thoát 2)")
        #expect(RunText.state(.succeeded, bundle: bundle, locale: locale) == "Thành công")
        #expect(RunText.counts(errors: 3, warnings: 1, bundle: bundle, locale: locale) == "Lỗi: 3, cảnh báo: 1")
        #expect(RunText.omitted(12, bundle: bundle, locale: locale) == "Còn 12 vấn đề không hiển thị")
        #expect(RunText.group(.scripts, bundle: bundle, locale: locale) == "Script")
        let outside = RunText.unresolved(.outsideProject, bundle: bundle, locale: locale)
        #expect(outside == "Tệp này nằm ngoài thư mục dự án.")
        let task = ProjectTask(kind: .make, name: "build", commandLine: "make build")
        #expect(RunText.runHelp(task, bundle: bundle, locale: locale) == "Chạy “build” trong một tab terminal mới")
        #expect(ToolWindow.run.title(bundle: bundle, locale: locale) == "Chạy")
        #expect(SidebarNavigatorItem.run.title(in: locale) == "Chạy")
    }

    @Test func theSummaryNamesTheTaskTheStateAndTheCounts() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let locale = Locale(identifier: "en")
        var record = RunRecord(task: RunPanelFixture.build, tabID: UUID(), folder: RunPanelFixture.project)
        record.state = .failed(exitStatus: 2)
        let problems = [
            BuildProblem(path: "a.c", line: 1, column: 2, severity: .error, message: "bad"),
            BuildProblem(path: "a.c", line: 3, column: nil, severity: .warning, message: "odd"),
        ]
        record.problems = RunProblemList(
            report: BuildProblemReport(problems: problems, omittedCount: 4),
            locations: [.unresolved(.missing), .unresolved(.missing)]
        )
        #expect(RunText.summary(of: record, bundle: bundle, locale: locale)
            == "build — Failed (exit 2) · Errors: 1, warnings: 1 · 4 more not shown")
        let row = try #require(record.problems?.rows.last)
        #expect(row.position == "3")
        #expect(RunText.help(of: row, bundle: bundle, locale: locale)
            == "odd\na.c:3\nThis file was not found in the project.")
    }
}

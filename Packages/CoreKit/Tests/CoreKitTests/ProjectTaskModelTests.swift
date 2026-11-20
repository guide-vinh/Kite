import CoreKit
import Testing

struct ProjectTaskModelTests {
    @Test func idIsStableAndSeparatesKindFolderAndName() {
        let first = ProjectTask(kind: .make, name: "build", commandLine: "make build")
        let again = ProjectTask(kind: .make, name: "build", detail: "Builds", commandLine: "make build")
        let script = ProjectTask(kind: .packageScript(.npm), name: "build", commandLine: "npm run build")
        let otherManager = ProjectTask(kind: .packageScript(.pnpm), name: "build", commandLine: "pnpm run build")
        let inFolder = ProjectTask(kind: .make, name: "build", commandLine: "make build", folder: "web")
        #expect(first.id == again.id)
        #expect(Set([first.id, script.id, otherManager.id, inFolder.id]).count == 4)
    }

    @Test func packageManagerExecutableWords() {
        #expect(PackageManager.allCases.map(\.executable) == ["npm", "pnpm", "yarn", "bun"])
    }

    @Test func reportCountsErrorsAndWarnings() {
        let problems: [BuildProblem] = [
            BuildProblem(path: "a.swift", line: 1, column: 2, severity: .error, message: "one"),
            BuildProblem(path: "a.swift", line: 2, column: nil, severity: .warning, message: "two"),
            BuildProblem(path: "b.ts", line: 3, column: 1, severity: .error, message: "three", code: "TS2322"),
            BuildProblem(path: "c.c", line: 4, column: 1, severity: .note, message: "four"),
        ]
        let report = BuildProblemReport(problems: problems, omittedCount: 7)
        #expect(report.errorCount == 2)
        #expect(report.warningCount == 1)
        #expect(report.omittedCount == 7)
    }
}

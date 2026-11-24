import CoreKit
@testable import ProcessKit
import Testing

/// Real-looking samples of every supported format (neutral invented project names).
struct BuildOutputProblemParserTests {
    private let parser = BuildOutputProblemParser()

    private func problems(_ output: String) -> [BuildProblem] {
        parser.report(for: output).problems
    }

    @Test func swiftBuildOutput() {
        let output = """
        Building for debugging...
        [1/4] Compiling Demo main.swift
        /work/Demo Project/Sources/Démo/main.swift:12:5: error: cannot find 'helper' in scope
         10 |
         11 | func run() {
         12 |     helper()
            |     `- error: cannot find 'helper' in scope
        /work/Demo Project/Sources/Démo/main.swift:3:9: warning: initialization of variable 'x' was never used
        /work/Demo Project/Sources/Démo/main.swift:12:5: error: cannot find 'helper' in scope
        error: emit-module command failed with exit code 1 (use -v to see invocation)
        <unknown>:0: error: unable to load standard library
        """
        #expect(problems(output) == [
            BuildProblem(
                path: "/work/Demo Project/Sources/Démo/main.swift",
                line: 12,
                column: 5,
                severity: .error,
                message: "cannot find 'helper' in scope"
            ),
            BuildProblem(
                path: "/work/Demo Project/Sources/Démo/main.swift",
                line: 3,
                column: 9,
                severity: .warning,
                message: "initialization of variable 'x' was never used"
            ),
        ])
    }

    @Test func clangOutputWithNoteAndRemark() {
        let output = """
        src/net/socket.c:42:17: warning: implicit conversion loses integer precision: 'long' to 'int' [-Wshorten-64-to-32]
        src/net/socket.c:40:3: note: previous definition is here
        src/net/socket.c:50:1: remark: loop not vectorized [-Rpass-missed=loop-vectorize]
        1 warning generated.
        """
        #expect(problems(output) == [
            BuildProblem(
                path: "src/net/socket.c",
                line: 42,
                column: 17,
                severity: .warning,
                message: "implicit conversion loses integer precision: 'long' to 'int' [-Wshorten-64-to-32]"
            ),
            BuildProblem(
                path: "src/net/socket.c",
                line: 40,
                column: 3,
                severity: .note,
                message: "previous definition is here"
            ),
            BuildProblem(
                path: "src/net/socket.c",
                line: 50,
                column: 1,
                severity: .note,
                message: "loop not vectorized [-Rpass-missed=loop-vectorize]"
            ),
        ])
    }

    @Test func gccFatalErrorAndLineOnlyLocation() {
        let output = """
        main.c:1:10: fatal error: missing.h: No such file or directory
            1 | #include "missing.h"
        compilation terminated.
        old/tool.c:7: error: expected ';' before '}' token
        """
        #expect(problems(output) == [
            BuildProblem(
                path: "main.c",
                line: 1,
                column: 10,
                severity: .error,
                message: "missing.h: No such file or directory"
            ),
            BuildProblem(
                path: "old/tool.c",
                line: 7,
                column: nil,
                severity: .error,
                message: "expected ';' before '}' token"
            ),
        ])
    }

    @Test func tscPlainFormat() {
        let output = """
        src/app.ts(3,7): error TS2322: Type 'string' is not assignable to type 'number'.
        src/old (copy).ts(10,1): warning TS6133: 'value' is declared but its value is never read.
        error TS5023: Unknown compiler option 'fake'.
        """
        #expect(problems(output) == [
            BuildProblem(
                path: "src/app.ts",
                line: 3,
                column: 7,
                severity: .error,
                message: "Type 'string' is not assignable to type 'number'.",
                code: "TS2322"
            ),
            BuildProblem(
                path: "src/old (copy).ts",
                line: 10,
                column: 1,
                severity: .warning,
                message: "'value' is declared but its value is never read.",
                code: "TS6133"
            ),
        ])
    }

    @Test func tscPrettyFormatWithColours() {
        let escape = "\u{1B}"
        let line = "\(escape)[96msrc/ứng dụng.ts\(escape)[0m:\(escape)[93m3\(escape)[0m:\(escape)[93m7\(escape)[0m - "
            + "\(escape)[91merror\(escape)[0m\(escape)[90m TS2322: \(escape)[0mType 'string' is not assignable."
        let output = line + "\n\n\(escape)[7m3\(escape)[0m const total: number = \"x\";\n\nFound 1 error.\n"
        #expect(problems(output) == [
            BuildProblem(
                path: "src/ứng dụng.ts",
                line: 3,
                column: 7,
                severity: .error,
                message: "Type 'string' is not assignable.",
                code: "TS2322"
            ),
        ])
    }

    @Test func eslintStylishFormat() {
        let output = """

        /work/demo app/src/index.js
           3:7   error    'unused' is assigned a value but never used  no-unused-vars
          10:1   warning  Unexpected console statement                 no-console
          12:3   error    Parsing error: Unexpected token

        /work/demo app/src/other.js
          1:1  warning  Rule from a plugin  @sample/plugin/rule-name

        ✖ 4 problems (2 errors, 2 warnings)
          3:7  error  orphan row after the summary  no-unused-vars
        """
        let file = "/work/demo app/src/index.js"
        #expect(problems(output) == [
            BuildProblem(
                path: file,
                line: 3,
                column: 7,
                severity: .error,
                message: "'unused' is assigned a value but never used",
                code: "no-unused-vars"
            ),
            BuildProblem(
                path: file,
                line: 10,
                column: 1,
                severity: .warning,
                message: "Unexpected console statement",
                code: "no-console"
            ),
            BuildProblem(
                path: file,
                line: 12,
                column: 3,
                severity: .error,
                message: "Parsing error: Unexpected token"
            ),
            BuildProblem(
                path: "/work/demo app/src/other.js",
                line: 1,
                column: 1,
                severity: .warning,
                message: "Rule from a plugin",
                code: "@sample/plugin/rule-name"
            ),
        ])
    }

    @Test func eslintUnixFormat() {
        let output = """
        /work/demo/src/a.js:3:7: 'unused' is assigned a value but never used. [Error/no-unused-vars]
        /work/demo/src/a.js:10:1: Unexpected console statement. [Warning/no-console]
        /work/demo/src/b.js:1:1: Parsing error: Unexpected token [Error]

        3 problems
        """
        #expect(problems(output) == [
            BuildProblem(
                path: "/work/demo/src/a.js",
                line: 3,
                column: 7,
                severity: .error,
                message: "'unused' is assigned a value but never used.",
                code: "no-unused-vars"
            ),
            BuildProblem(
                path: "/work/demo/src/a.js",
                line: 10,
                column: 1,
                severity: .warning,
                message: "Unexpected console statement.",
                code: "no-console"
            ),
            BuildProblem(
                path: "/work/demo/src/b.js",
                line: 1,
                column: 1,
                severity: .error,
                message: "Parsing error: Unexpected token"
            ),
        ])
    }

    @Test func eslintCompactFormat() {
        let output = """
        /work/my demo/src/a.js: line 3, col 7, Error - 'unused' is assigned a value but never used. (no-unused-vars)
        /work/my demo/src/a.js: line 10, col 1, Warning - Unexpected console statement. (no-console)
        /work/my demo/src/b.js: line 2, col 5, Error - Parsing error: Unexpected token )

        3 problems
        """
        #expect(problems(output) == [
            BuildProblem(
                path: "/work/my demo/src/a.js",
                line: 3,
                column: 7,
                severity: .error,
                message: "'unused' is assigned a value but never used.",
                code: "no-unused-vars"
            ),
            BuildProblem(
                path: "/work/my demo/src/a.js",
                line: 10,
                column: 1,
                severity: .warning,
                message: "Unexpected console statement.",
                code: "no-console"
            ),
            BuildProblem(
                path: "/work/my demo/src/b.js",
                line: 2,
                column: 5,
                severity: .error,
                message: "Parsing error: Unexpected token )"
            ),
        ])
    }

    @Test func linesWithoutAPathAreIgnored() {
        let output = """
        error: no such module 'Missing'
        ld: warning: directory not found for option '-L/fake'
        make: *** [build] Error 2
        warning: unhandled file
        npm ERR! code ELIFECYCLE
           3:7  error  stylish row without a header  no-unused-vars
        """
        #expect(problems(output).isEmpty)
    }

    @Test func coloursAndHyperlinksAreStrippedFirst() {
        let escape = "\u{1B}"
        let link = "\(escape)]8;;file:///work/a.swift\(escape)\\a.swift\(escape)]8;;\(escape)\\"
        let output = "\(escape)[1m\(link):4:2: \(escape)[0;1;31merror: \(escape)[0m\(escape)[1mbad thing\(escape)[0m\n"
            + "\(escape)]0;window title\u{07}\(escape)(Bb.swift:5:1: warning: other\r\n"
        #expect(problems(output) == [
            BuildProblem(path: "a.swift", line: 4, column: 2, severity: .error, message: "bad thing"),
            BuildProblem(path: "b.swift", line: 5, column: 1, severity: .warning, message: "other"),
        ])
    }
}

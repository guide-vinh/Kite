@testable import EditorKit
import Testing

struct SyntaxLanguageDetectionTests {
    @Test(arguments: [
        ("main.swift", SyntaxLanguage.swift), ("Package.swift", .swift),
        ("app.js", .javaScript), ("view.jsx", .javaScript), ("tool.mjs", .javaScript), ("conf.cjs", .javaScript),
        ("index.ts", .typeScript), ("App.tsx", .typeScript), ("x.mts", .typeScript),
        ("package.json", .json), ("tsconfig.jsonc", .json), (".eslintrc.json", .json),
        ("ci.yml", .yaml), ("compose.yaml", .yaml),
        ("README.md", .markdown), ("CLAUDE.MD", .markdown), ("notes.markdown", .markdown),
        ("script.py", .python), ("stubs.pyi", .python),
        ("run.sh", .shell), ("init.bash", .shell), ("prompt.zsh", .shell),
        (".zshrc", .shell), (".bashrc", .shell), (".profile", .shell),
        ("Makefile", .plainText), ("notes.txt", .plainText), ("LICENSE", .plainText), (".gitignore", .plainText),
        ("archive.tar.gz", .plainText),
    ])
    func detectsByFileName(fileName: String, expected: SyntaxLanguage) {
        #expect(SyntaxLanguage.detect(fileName: fileName, firstLine: nil) == expected)
    }

    @Test(arguments: [
        ("#!/usr/bin/env python3", SyntaxLanguage.python),
        ("#!/usr/bin/env python3.12", .python),
        ("#!/usr/bin/python", .python),
        ("#!/bin/sh", .shell),
        ("#!/bin/bash -e", .shell),
        ("#!/usr/bin/env zsh", .shell),
        ("#!/usr/bin/env node", .javaScript),
        ("#!/usr/bin/env -S node --no-warnings", .javaScript),
        ("#!/usr/bin/env swift", .swift),
        ("#!/usr/bin/env ruby", .plainText),
        ("# not a shebang", .plainText),
        ("#!", .plainText),
    ])
    func detectsByShebang(firstLine: String, expected: SyntaxLanguage) {
        #expect(SyntaxLanguage.detect(fileName: "script", firstLine: firstLine) == expected)
    }

    @Test func fileExtensionWinsOverShebang() {
        #expect(SyntaxLanguage.detect(fileName: "tool.py", firstLine: "#!/bin/sh") == .python)
    }

    @Test func everyLanguageHasATokenizer() {
        for language in SyntaxLanguage.allCases {
            let result = language.tokenizer.tokenize(line: "let x = \"1\" // 2", startState: .normal)
            TokenAssertions.expectWellFormed(result, line: "let x = \"1\" // 2")
        }
    }
}

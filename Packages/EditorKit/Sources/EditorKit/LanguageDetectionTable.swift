/// File-name, extension and shebang tables for `SyntaxLanguage.detect`.
///
/// Shell dotfiles (`.zshrc`, `.bashrc`, …) are shell. `Makefile` is plain text on purpose: make syntax
/// (`$(VAR)`, recipes, `:` rules) would be mis-colored by the shell rules. Extensions are case-insensitive.
enum LanguageDetectionTable {
    private static let shebangPrefix = "#!"
    private static let envCommand = "env"
    private static let optionPrefix: Character = "-"

    static let extensions: [String: SyntaxLanguage] = [
        "swift": .swift,
        "js": .javaScript, "jsx": .javaScript, "mjs": .javaScript, "cjs": .javaScript,
        "ts": .typeScript, "tsx": .typeScript, "mts": .typeScript, "cts": .typeScript,
        "json": .json, "jsonc": .json,
        "yml": .yaml, "yaml": .yaml,
        "md": .markdown, "markdown": .markdown, "mdx": .markdown,
        "py": .python, "pyi": .python, "pyw": .python,
        "sh": .shell, "bash": .shell, "zsh": .shell, "ksh": .shell, "command": .shell,
        "txt": .plainText,
    ]

    static let fileNames: [String: SyntaxLanguage] = [
        ".zshrc": .shell, ".zshenv": .shell, ".zprofile": .shell, ".zlogin": .shell, ".zlogout": .shell,
        ".bashrc": .shell, ".bash_profile": .shell, ".bash_logout": .shell, ".profile": .shell,
        "Makefile": .plainText, "makefile": .plainText, "GNUmakefile": .plainText,
    ]

    /// Interpreter names (after the path and an optional `env`) to languages; `python3.12` matches `python`.
    static let interpreters: [String: SyntaxLanguage] = [
        "python": .python, "python2": .python, "python3": .python,
        "sh": .shell, "bash": .shell, "zsh": .shell, "dash": .shell, "ksh": .shell,
        "node": .javaScript, "deno": .javaScript, "bun": .javaScript,
        "ts-node": .typeScript, "tsx": .typeScript,
        "swift": .swift,
    ]

    static func language(forFileName fileName: String) -> SyntaxLanguage? {
        if let language = fileNames[fileName] {
            return language
        }
        guard let dot = fileName.lastIndex(of: "."), dot != fileName.startIndex else {
            return nil
        }
        return extensions[fileName[fileName.index(after: dot)...].lowercased()]
    }

    /// `#!/bin/sh`, `#!/usr/bin/env python3`, `#!/usr/bin/env -S node --flag`.
    static func language(forShebang line: String) -> SyntaxLanguage? {
        guard line.hasPrefix(shebangPrefix) else {
            return nil
        }
        let words = line.dropFirst(shebangPrefix.count).split(whereSeparator: \.isWhitespace)
        guard let command = words.first?.split(separator: "/").last else {
            return nil
        }
        var name = String(command)
        if name == envCommand {
            guard let program = words.dropFirst().first(where: { !$0.hasPrefix(String(optionPrefix)) }) else {
                return nil
            }
            name = String(program.split(separator: "/").last ?? program)
        }
        if let language = interpreters[name] {
            return language
        }
        let base = name.prefix { $0 != "." }
        return interpreters[String(base)]
    }
}

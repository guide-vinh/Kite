import Foundation

/// The one file-type → SF Symbol table (Floating Glass spec §7, CodeEdit study §2.3, r6 shared change 5) used by the
/// file tree, the Changes list and the editor tabs. System (NSWorkspace) icons are kept for Get Info only.
///
/// A file maps by its full name first (`Makefile`, `Package.resolved`), then by its lowercased extension; anything
/// else is `.other` (`doc`). Pure; `FileTypeSymbolTests` covers the table and that every symbol is a real SF Symbol.
enum FileTypeSymbol: CaseIterable, Sendable, Equatable {
    case folder
    case package
    case symlink
    case swift
    case sourceCode
    case styleSheet
    case structuredData
    case script
    case table
    case entitlements
    case configuration
    case text
    case richText
    case strings
    case image
    case video
    case audio
    case archive
    case lockFile
    case other

    /// A tree item: a link to a folder is a folder (FIXBASICS: it opens as one); other links keep their own symbol,
    /// then packages, folders, files.
    static func item(named name: String, isDirectory: Bool, isPackage: Bool, isSymlink: Bool) -> FileTypeSymbol {
        if isSymlink, !isDirectory {
            return .symlink
        }
        if isPackage {
            return .package
        }
        return isDirectory ? .folder : file(named: name)
    }

    /// A regular file named `name` (the last path component).
    static func file(named name: String) -> FileTypeSymbol {
        if let byName = byFileName[name] {
            return byName
        }
        let pathExtension = (name as NSString).pathExtension.lowercased()
        return byExtension[pathExtension] ?? .other
    }

    /// The SF Symbol.
    var symbolName: String {
        switch self {
        case .folder: SymbolName.fileFolder
        case .package: SymbolName.filePackage
        case .symlink: SymbolName.symlink
        case .swift: SymbolName.fileSwift
        case .sourceCode: SymbolName.fileSourceCode
        case .styleSheet: SymbolName.fileStyleSheet
        case .structuredData: SymbolName.fileStructuredData
        case .script: SymbolName.fileScript
        case .table: SymbolName.fileTable
        case .entitlements: SymbolName.fileEntitlements
        case .configuration: SymbolName.fileConfiguration
        case .text: SymbolName.fileText
        case .richText: SymbolName.fileRichText
        case .strings: SymbolName.fileStrings
        case .image: SymbolName.fileImage
        case .video: SymbolName.fileVideo
        case .audio: SymbolName.fileAudio
        case .archive: SymbolName.fileArchive
        case .lockFile: SymbolName.fileLock
        case .other: SymbolName.fileOther
        }
    }

    /// The colour role: accent folders, code-tinted source files, secondary otherwise.
    var tint: FileSymbolTint {
        switch self {
        case .folder: .folder
        case .swift, .sourceCode: .code
        default: .neutral
        }
    }

    /// Exact file names that decide the type regardless of the extension.
    static let byFileName: [String: FileTypeSymbol] = [
        "Makefile": .script, "makefile": .script, "GNUmakefile": .script, "Dockerfile": .script,
        "Package.resolved": .lockFile, "Podfile.lock": .lockFile, "Gemfile.lock": .lockFile,
    ]

    /// Lowercased extensions.
    static let byExtension: [String: FileTypeSymbol] = Dictionary(
        uniqueKeysWithValues: extensionGroups.flatMap { symbol, extensions in extensions.map { ($0, symbol) } }
    )

    private static let extensionGroups: [(FileTypeSymbol, [String])] = [
        (.swift, ["swift"]),
        (.sourceCode, [
            "c", "h", "m", "mm", "cc", "cpp", "cxx", "hpp", "hh", "js", "mjs", "cjs", "jsx", "ts", "tsx", "py", "rb",
            "rs", "go", "java", "kt", "kts", "cs", "php", "lua", "pl", "scala", "dart", "zig", "html", "htm", "xml",
            "svg", "vue", "sql", "metal",
        ]),
        (.styleSheet, ["css", "scss", "sass", "less"]),
        (.structuredData, ["json", "jsonc", "geojson"]),
        (.script, ["sh", "bash", "zsh", "fish", "command", "mk"]),
        (.table, ["plist", "csv", "tsv"]),
        (.entitlements, ["entitlements"]),
        (.configuration, ["xcconfig", "ini", "cfg", "conf", "editorconfig", "toml"]),
        (.text, ["md", "markdown", "txt", "text", "log", "rst", "yml", "yaml"]),
        (.richText, ["rtf", "pdf"]),
        (.strings, ["strings", "stringsdict", "xcstrings"]),
        (.image, ["png", "jpg", "jpeg", "gif", "heic", "tif", "tiff", "bmp", "webp", "ico", "icns"]),
        (.video, ["mov", "mp4", "m4v", "avi", "mkv", "webm"]),
        (.audio, ["mp3", "wav", "aif", "aiff", "m4a", "flac", "ogg", "caf"]),
        (.archive, ["zip", "tar", "gz", "tgz", "bz2", "xz", "7z", "rar"]),
        (.lockFile, ["lock", "resolved"]),
    ]
}

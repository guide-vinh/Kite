/// SF Symbols of the file-type icon language (Floating Glass spec §7; CodeEdit study §2.3): the tree, the Changes list
/// and the editor tabs. Real SF Symbols only (`FileTypeSymbolTests` resolves each one). `FileTypeSymbol` maps types
/// to them.
extension SymbolName {
    /// A folder in the tree (`AccentColor`).
    static let fileFolder = "folder.fill"
    /// A package (`.app`, `.xcodeproj`, …), shown as one item.
    static let filePackage = "shippingbox"
    /// A Swift file (code tint).
    static let fileSwift = "swift"
    /// Other source code (code tint).
    static let fileSourceCode = "chevron.left.forwardslash.chevron.right"
    /// Style sheets.
    static let fileStyleSheet = "curlybraces"
    /// JSON and other structured data.
    static let fileStructuredData = "curlybraces.square"
    /// Shell scripts and Makefiles.
    static let fileScript = "terminal"
    /// Property lists and tables (CSV / TSV).
    static let fileTable = "tablecells"
    /// Entitlements.
    static let fileEntitlements = "checkmark.seal"
    /// Build and editor configuration (`.xcconfig`, `.ini`, …).
    static let fileConfiguration = "gearshape.2"
    /// Text, Markdown and YAML (spec §7).
    static let fileText = "doc.text"
    /// Rich text and PDF.
    static let fileRichText = "doc.richtext"
    /// Localized strings.
    static let fileStrings = "text.quote"
    /// Images.
    static let fileImage = "photo"
    /// Video.
    static let fileVideo = "film"
    /// Audio.
    static let fileAudio = "speaker.wave.2"
    /// Archives.
    static let fileArchive = "doc.zipper"
    /// Lock files (`Package.resolved`, `*.lock`).
    static let fileLock = "lock.doc"
    /// Any other file.
    static let fileOther = "doc"
}

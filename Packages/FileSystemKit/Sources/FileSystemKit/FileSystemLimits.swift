/// Size limits of FileSystemKit's search services.
public enum FileSystemLimits {
    /// Find in Files (folder walk) skips files larger than this many bytes: 2 MiB is far beyond typical source files
    /// and keeps one file's line split fast.
    public static let contentSearchMaxFileBytes = 2 * 1024 * 1024
    /// Matching lines reported per file before moving on to the next file (same role as `git grep --max-count`).
    public static let contentSearchMaxMatchesPerFile = 100
    /// Quick Open checks for cancellation once every this many candidates while scoring.
    public static let indexSearchCancellationStride = 4096
    /// Task detection reads at most this many bytes of a Makefile or `package.json`; a larger file is reported as
    /// too large. 1 MiB is far beyond a hand-written manifest.
    public static let projectTaskManifestMaxBytes = 1024 * 1024
    /// Task detection looks for `Package.swift` at the project root and this many folder levels below it.
    public static let swiftPackageSearchDepth = 2

    /// Folders watched directly at once, over all open projects (`VnodeFolderWatcher`): each holds a file descriptor,
    /// and an app starts with a limit of 256 of them. A project's root folder is watched even beyond this.
    public static let maxWatchedFolders = 64

    /// Keep Both tries names up to this number ("notes 999.txt") before it gives up.
    static let maxKeepBothNumber = 999

    /// The project icon search looks for an `.xcassets` catalog in folders down to this many levels below the root
    /// (`ios/Runner/Assets.xcassets`, `App/Resources/Assets.xcassets`: the catalog itself 3 levels down).
    public static let projectIconCatalogSearchDepth = 3
    /// The project icon search lists at most this many folders while looking for a catalog or an `.icns`, so a huge
    /// tree costs no more than a small one.
    public static let projectIconMaxFoldersListed = 256
    /// A catalog's `Contents.json` larger than this many bytes is not read (a real one is about 1–5 KiB).
    public static let projectIconContentsMaxBytes = 64 * 1024
    /// Icons are decoded at this many times the requested pixel size before their transparent margins are trimmed,
    /// so a macOS icon (its squircle inset by about a tenth) still fills the requested size after trimming.
    public static let projectIconDecodeHeadroom = 2
    /// Pixels at least this opaque (0–255) count as the icon when its transparent margins are trimmed; fainter ones
    /// (a macOS icon's drop shadow) are trimmed away.
    public static let projectIconTrimAlphaThreshold: UInt8 = 128
}

import CoreKit

/// The only variables the login-shell capture starts from (allowlist). Everything else is built by the shell's
/// startup files (`/etc/zprofile` → `path_helper`, `.zprofile`, `.zshrc`, ...), like a launchd-started shell.
/// Nothing from Kite's own process environment passes through except `textEncoding`.
enum LoginShellBaseEnvironmentKey {
    /// Home directory, so the shell finds its rc files. From the account record (`getpwuid_r`: `pw_dir`).
    static let home = "HOME"
    /// Account name. From the account record (`getpwuid_r`: `pw_name`).
    static let user = "USER"
    /// Same value as `USER`; set by `login(1)` and expected by some tools.
    static let logName = "LOGNAME"
    /// Path of the shell actually executed (the resolved shell URL); omitted when there is none.
    static let shell = "SHELL"
    /// Per-user temp dir: `confstr(_CS_DARWIN_USER_TEMP_DIR)`, else `FileManager.default.temporaryDirectory`.
    static let temporaryDirectory = "TMPDIR"
    /// `ll_RR.UTF-8` from the current `Locale`, only when macOS has that locale (`UTF8LocaleVariable`).
    static let lang = UTF8LocaleVariable.langKey
    /// `UTF-8` when `lang` is omitted, so the login shell still runs in UTF-8.
    static let characterType = UTF8LocaleVariable.characterTypeKey
    /// Never set by Kite; read from the capture only, as the user's own choice of locale.
    static let allCategories = "LC_ALL"
    /// System default search path `confstr(_CS_PATH)`; `path_helper` and rc files extend it.
    static let path = "PATH"
    /// CoreFoundation text encoding set by launchd per user; copied from the inherited environment if present.
    static let textEncoding = "__CF_USER_TEXT_ENCODING"

    /// Every allowed key.
    static let all: Set<String> = [
        home, user, logName, shell, temporaryDirectory, lang, characterType, path, textEncoding,
    ]
}

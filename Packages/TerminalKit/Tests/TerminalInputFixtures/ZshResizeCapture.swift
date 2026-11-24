/// zsh 5.9 (`/bin/zsh -i`) captured in a PTY with a temporary `ZDOTDIR` whose `.zshrc` only sets `PROMPT`, `TERM`
/// xterm-256color, `LC_ALL=C`, 24 rows (brief G1-B2, step 1). Each stream is byte for byte what zsh wrote; only the
/// runs of spaces of PROMPT_SP are spelled with `String(repeating:)`, and the folder name is an invented one.
///
/// On SIGWINCH zsh moves up the rows it counted between the prompt's start and the cursor **at the old width**
/// (`CSI A`), returns to column 0, erases to the end of the screen (`CSI J`) and draws the prompt again.
public enum ZshResizeCapture {
    /// The narrow width the demo's font change gives (brief: 86 to 59 columns).
    public static let narrow = 59
    /// The demo's width before the font change.
    public static let wide = 86
    /// The rows of the captured PTY.
    public static let rows = 24

    public static let prompt = "user@host project-folder-A9675143-E24F-4049-819A-DCFC5A055D42 % "
    public static let topLine = "top line of prompt"
    public static let typed = "echo one two three four five six seven nine ten"

    public static let all: [ZshResizeCase] = [shrink, grow, typedShrink, typedGrow, twoLineShrink]

    /// A one-row prompt at 86 columns that needs two rows at 59.
    public static let shrink = ZshResizeCase(
        name: "shrink 86 to 59",
        fromColumns: wide,
        toColumns: narrow,
        start: promptStart(columns: wide) + prompt + csi("K") + csi("?2004h"),
        winch: "\r\r" + resetStyle + csi("J") + prompt,
        promptLines: [prompt]
    )

    /// The same prompt at 59 columns (two rows) that fits one row at 86: zsh moves up one row first.
    public static let grow = ZshResizeCase(
        name: "grow 59 to 86",
        fromColumns: narrow,
        toColumns: wide,
        start: promptStart(columns: narrow) + prompt + csi("K") + csi("?2004h"),
        winch: "\r\r" + csi("A") + resetStyle + csi("J") + prompt,
        promptLines: [prompt]
    )

    /// A typed command after the prompt: two rows at 86 and two rows at 59 (wrapped before and after).
    public static let typedShrink = ZshResizeCase(
        name: "typed command shrink 86 to 59",
        fromColumns: wide,
        toColumns: narrow,
        start: promptStart(columns: wide) + prompt + csi("K") + csi("?2004h")
            + "e\u{08}echo one two three fou \r" + csi("K") + "r\rr five six seven nine ten",
        winch: csi("A") + "\r\r" + resetStyle + csi("J") + prompt + typed + "\r\r\n" + csi("K") + csi("A") + csi("52C"),
        promptLines: [prompt + typed]
    )

    /// The typed command at 59 columns (two rows) that still needs two rows at 86.
    public static let typedGrow = ZshResizeCase(
        name: "typed command grow 59 to 86",
        fromColumns: narrow,
        toColumns: wide,
        start: promptStart(columns: narrow) + prompt + csi("K") + csi("?2004h") + "e\u{08}" + typed,
        winch: "\r\r" + csi("A") + resetStyle + csi("J") + prompt + typed + csi("K"),
        promptLines: [prompt + typed]
    )

    /// A two-line prompt (`PROMPT=$'top line of prompt\n…'`): zsh moves up over its first line.
    public static let twoLineShrink = ZshResizeCase(
        name: "two-line prompt shrink 86 to 59",
        fromColumns: wide,
        toColumns: narrow,
        start: promptStart(columns: wide) + topLine + "\r\n" + prompt + csi("K") + csi("?2004h"),
        winch: "\r\r" + csi("A") + resetStyle + csi("J") + topLine + "\r\n" + prompt,
        promptLines: [topLine, prompt]
    )

    /// `CSI 0m CSI 27m CSI 24m`, which zsh sends before each prompt.
    private static let resetStyle = csi("0m") + csi("27m") + csi("24m")

    /// PROMPT_SP (the inverse `%` and a row of spaces), then the return to column 0 before the prompt.
    private static func promptStart(columns: Int) -> String {
        csi("1m") + csi("7m") + "%" + csi("27m") + csi("1m") + csi("0m") + String(repeating: " ", count: columns - 1)
            + "\r \r\r" + resetStyle + csi("J")
    }

    private static func csi(_ body: String) -> String {
        "\u{1B}[" + body
    }
}

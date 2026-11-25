import Foundation

/// File names, file contents and git data of the fixtures, as in the user's `kiem-tra.sh` with neutral English names.
/// `Sample.swift` and `README.md` have no trailing newline on purpose (check X adds it on save).
public enum FixtureContents {
    public static let originRepo = "origin.git"
    public static let inSyncRepo = "in-sync"
    public static let aheadRepo = "ahead"
    public static let editorSample = "editor-sample"
    public static let openLater = "open-later"
    public static let openLaterFolders = ["one", "two"]
    public static let third = "third"
    public static let binFolder = "bin"
    public static let standIn = "kite-stand-in"
    public static let branch = "main"
    public static let authorName = "Sample Author"
    public static let authorEmail = "author@example.invalid"

    public static let notesFile = "README.md"
    public static let notesText = "notes\n"
    public static let notesCommit = "Add notes"
    public static let aheadAppend = "more\n"
    public static let aheadCommit = "Extend notes with a longer first line to check the amend field width"

    public static let sampleSwiftFile = "Sample.swift"
    public static let sampleSwift = """
    struct Sample {
        let value = 1
        let label = "value (in a string)"

        func describe() -> String {
            let hidden = value + 1
    \treturn "\\(label): \\(hidden) and value again"
        }

        func longLine() -> String { "This line is long on purpose so that soft wrap has something to wrap inside \
    the editor panel, with value at the end" }
    }
    """

    public static let readmeFile = "README.md"
    public static let stripesFile = "stripes.png"
    public static let readme = """
    # Sample notes

    A small page for the preview.

    - [Guide](docs/guide.md)
    - [Website](https://example.com)

    ![Stripes](stripes.png)

    ![Build status](https://example.com/badge.png)
    """

    public static let guideFolder = "docs"
    public static let guideFile = "guide.md"
    public static let guide = "# Guide\n\nOpened from a relative link.\n"

    public static let thirdReadme = "folder three\n"

    public static func openLaterReadme(_ folder: String) -> String {
        "folder \(folder)\n"
    }

    /// `projects/p1`…`projects/p8`: small git repos for the 8-project checks (V1.switch8, V1.perf).
    public static let projectsFolder = "projects"
    public static let projectCount = 8
    public static let projectNames = (1 ... projectCount).map { "p\($0)" }

    public static func projectReadme(_ name: String) -> String {
        "Sample project \(name)\n"
    }

    public static func projectCommit(_ name: String) -> String {
        "Add notes for \(name)"
    }

    public static let standInScript = "#!/bin/sh\necho stand-in running\nsleep 5\n"
    /// rwxr-xr-x
    public static let executablePermissions = 0o755
}

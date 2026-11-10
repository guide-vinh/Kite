import Foundation

/// The fixed Markdown note of `EditorPreviewSnapshotTests` (never a repository file, so the renders are stable): every
/// block kind the preview draws, a link, a local image inside the project and a remote image that is never loaded.
enum EditorPreviewSnapshotSample {
    /// Where the note's local image resolves (`docs/` + `images/kite-window.png`).
    static let localImagePath = "docs/images/kite-window.png"

    static let note = """
    # Kite Notes

    A small **native** editor for *everyday* work. See [the setup guide](setup.md) or \
    [the website](https://example.org/kite).

    ## Checklist

    - Open a folder with `⌘O`
    - Review the changes
      - Stage the hunks you want
    - [x] Write the release notes
    - [ ] Tag the build

    1. Build
    2. Test

    > Keep it small and fast.
    > Every second matters.

    ```swift
    let greeting = "Hello, Kite"
    print(greeting)
    ```

    | File | Lines | Status |
    | :--- | ---: | :---: |
    | WordCounter.swift | 120 | Modified |
    | README.md | 48 | Added |

    ![Kite window](images/kite-window.png)

    ![Build status](https://example.org/badge.svg)

    <div align="center">Raw HTML stays text</div>

    ---

    ### Notes
    Last line of the note.
    """
}

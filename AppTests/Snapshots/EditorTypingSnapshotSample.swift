/// The fixed text of the soft wrap render (`EditorTypingSnapshotTests`): YAML with lines far longer than the editor at
/// the minimum window, neutral invented names.
enum EditorTypingSnapshotSample {
    static let longLines = """
    name: Lantern
    description: A small reading lamp app that keeps a list of shelves, remembers the last page of every book and \
    syncs nothing anywhere, because every note stays on this machine.
    targets:
      Lantern:
        sources: [Sources/Lantern, Sources/Shared, Resources/Lantern, Resources/Shared, Generated/Lantern]
        settings: { PRODUCT_NAME: Lantern, MARKETING_VERSION: 1.4.2, CURRENT_PROJECT_VERSION: 42, ENABLE_TESTS: YES }
    notes: Wrapped lines continue under the start of the line; the line numbers count each line once.

    """
}

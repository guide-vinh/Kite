import AppKit
@testable import Kite

/// The render variants a snapshot suite renders (brief RV1-P3 A; RV1 report §1.3 call 5). The axes are appearance,
/// UI text size, locale and theme. Reduced (the default): of the axes a test varies, only the combination where every
/// varied axis is at its normal value and the one where every varied axis is at its worst value. Full: every
/// combination, with `KITE_RENDER_FULL` set (xcodebuild `TEST_RUNNER_KITE_RENDER_FULL=1`, as
/// `scripts/render/run-renders.sh` passes it), and always for `alwaysFullSuites`. States (shots, narrow or wide,
/// sidebar shown, engines, surfaces) are not variants: a suite loops them as before.
///
/// Audit mode (`make test`: no `KITE_SNAPSHOT_DIR`) keeps only the worst combination of each state, for every suite,
/// the always-full ones and a `KITE_RENDER_FULL` request included (Lead decision, brief RV1-P4 C): the audit judges
/// the variant most likely to break (dark, Vietnamese, Extra Large, Kite Sky); renders keep normal and worst.
///
/// Use: one matrix per test (`RenderMatrix(suite: Self.self)`), narrowed by every axis value fixed so far
/// (`with(size:in:)`, also for `@Test` arguments), filtering each axis it loops (`sizes(_:)`) and its `@Test`
/// argument lists (`pairs(_:_:)` for two axes given as arguments). Pure; no window or main-actor state.
struct RenderMatrix: Equatable, Sendable {
    typealias Appearance = (name: String, appearance: NSAppearance.Name)

    /// The environment variable that asks for every combination.
    static let fullVariable = "KITE_RENDER_FULL"

    /// Suites that always render every combination, reduced matrix or not: the text sizes sheet (it compares the
    /// sizes side by side), the themes overview (it compares the themes) and Settings (text-dense). Keep this the one
    /// list of them.
    static let alwaysFullSuites: Set<String> = [
        "TextSizeSnapshotTests",
        "ThemesOverviewSnapshotTests",
        "SettingsSnapshotTests",
    ]

    /// Every combination is kept.
    let isFull: Bool
    /// The ends of the matrix the axis values fixed so far still allow (`with`).
    let levels: RenderLevels

    init(isFull: Bool, levels: RenderLevels = .both) {
        self.isFull = isFull
        self.levels = levels
    }

    /// The matrix of the suite `suite` (its type name is matched against `alwaysFullSuites`) in `environment`: worst
    /// only in audit mode, else reduced or full.
    init(suite: Any.Type, environment: [String: String] = ProcessInfo.processInfo.environment) {
        self.init(suiteName: String(describing: suite), environment: environment)
    }

    init(suiteName: String, environment: [String: String]) {
        guard Self.isRendering(in: environment) else {
            self.init(isFull: false, levels: .worst)
            return
        }
        self.init(isFull: Self.alwaysFullSuites.contains(suiteName) || Self.isFullRequested(in: environment))
    }

    /// PNG renders are requested (`KITE_SNAPSHOT_DIR` is set, as `SnapshotRenderer.isRendering` reads it); otherwise
    /// the fixtures run in audit mode.
    static func isRendering(in environment: [String: String]) -> Bool {
        environment[SnapshotRenderer.outputDirectoryVariable] != nil
    }

    /// `KITE_RENDER_FULL` is set to anything but empty or `0`.
    static func isFullRequested(in environment: [String: String]) -> Bool {
        guard let value = environment[fullVariable] else {
            return false
        }
        return !value.isEmpty && value != "0"
    }

    // MARK: Filtering an axis

    /// The appearances of `list` the matrix keeps.
    func appearances(_ list: [Appearance] = SnapshotRenderer.appearances) -> [Appearance] {
        let names = list.map(\.appearance)
        return list.filter { keeps(Self.levels(ofAppearance: $0.appearance, in: names)) }
    }

    /// The text sizes of `list` the matrix keeps.
    func sizes(_ list: [UITextSize]) -> [UITextSize] {
        list.filter { keeps(Self.levels(ofSize: $0, in: list)) }
    }

    /// The locales (`en`, `vi`) of `list` the matrix keeps.
    func languages(_ list: [String]) -> [String] {
        list.filter { keeps(Self.levels(ofLanguage: $0, in: list)) }
    }

    /// The themes of `list` the matrix keeps.
    func themes(_ list: [ThemeID]) -> [ThemeID] {
        list.filter { keeps(Self.levels(ofTheme: $0, in: list)) }
    }

    /// The (size, locale) pairs the matrix keeps, for a test that takes both as `@Test` arguments.
    func pairs(_ sizes: [UITextSize], _ languages: [String]) -> [(UITextSize, String)] {
        sizes.flatMap { size in
            with(size: size, in: sizes).languages(languages).map { (size, $0) }
        }
    }

    // MARK: Narrowing by a fixed value

    func with(appearance: NSAppearance.Name, in list: [Appearance] = SnapshotRenderer.appearances) -> RenderMatrix {
        narrowed(by: Self.levels(ofAppearance: appearance, in: list.map(\.appearance)))
    }

    func with(size: UITextSize, in list: [UITextSize]) -> RenderMatrix {
        narrowed(by: Self.levels(ofSize: size, in: list))
    }

    func with(language: String, in list: [String]) -> RenderMatrix {
        narrowed(by: Self.levels(ofLanguage: language, in: list))
    }

    /// Narrowed by a (size, locale) pair of `pairs(_:_:)`.
    func with(size: UITextSize, in sizes: [UITextSize], language: String, in languages: [String]) -> RenderMatrix {
        with(size: size, in: sizes).with(language: language, in: languages)
    }

    func with(theme: ThemeID, in list: [ThemeID]) -> RenderMatrix {
        narrowed(by: Self.levels(ofTheme: theme, in: list))
    }

    /// A combination with these levels is rendered.
    func keeps(_ valueLevels: RenderLevels) -> Bool {
        isFull || !levels.intersection(valueLevels).isEmpty
    }

    private func narrowed(by valueLevels: RenderLevels) -> RenderMatrix {
        isFull ? self : RenderMatrix(isFull: false, levels: levels.intersection(valueLevels))
    }

    // MARK: The normal and worst value of each axis

    /// Normal: light (else the first listed); worst: dark (else the last listed).
    static func levels(ofAppearance value: NSAppearance.Name, in list: [NSAppearance.Name]) -> RenderLevels {
        let normal = list.contains(.aqua) ? .aqua : list.first
        let worst = list.contains(.darkAqua) ? .darkAqua : list.last
        return .of(value, normal: normal, worst: worst)
    }

    /// Normal: Medium (else the first listed); worst: Extra Large (else the largest listed).
    static func levels(ofSize value: UITextSize, in list: [UITextSize]) -> RenderLevels {
        let order = UITextSize.allCases
        let normal = list.contains(.medium) ? .medium : list.first
        let largest = list.max { (order.firstIndex(of: $0) ?? 0) < (order.firstIndex(of: $1) ?? 0) }
        return .of(value, normal: normal, worst: largest)
    }

    /// Normal: English (else the first listed); worst: Vietnamese (else the last listed).
    static func levels(ofLanguage value: String, in list: [String]) -> RenderLevels {
        let normal = list.contains(englishCode) ? englishCode : list.first
        let worst = list.contains(vietnameseCode) ? vietnameseCode : list.last
        return .of(value, normal: normal, worst: worst)
    }

    /// Normal and worst: Kite Sky (else the first listed).
    static func levels(ofTheme value: ThemeID, in list: [ThemeID]) -> RenderLevels {
        let both = list.contains(.kiteSky) ? .kiteSky : list.first
        return .of(value, normal: both, worst: both)
    }

    private static let englishCode = "en"
    private static let vietnameseCode = "vi"
}

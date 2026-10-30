@testable import Kite

/// A fixed list of monospaced families; counts how often it was asked.
@MainActor
final class FakeMonospacedFontLister: MonospacedFontListing {
    static let menlo = TerminalFontFamily(familyName: "Menlo", fontName: "Menlo-Regular")
    static let monaco = TerminalFontFamily(familyName: "Monaco", fontName: "Monaco")

    let families: [TerminalFontFamily]
    private(set) var calls = 0

    init(families: [TerminalFontFamily] = [menlo, monaco]) {
        self.families = families
    }

    func monospacedFamilies() -> [TerminalFontFamily] {
        calls += 1
        return families
    }
}

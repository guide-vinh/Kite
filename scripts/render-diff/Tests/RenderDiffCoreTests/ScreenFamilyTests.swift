import RenderDiffCore
import Testing

struct ScreenFamilyTests {
    @Test(arguments: [
        ("hook-long-fern-extraLarge-dark.png", "hook-long"),
        ("max-normal-min-extraLarge-vi-dark.png", "max-normal-min"),
        ("cursor-settings-terminal-extraLarge-vi-light.png", "cursor-settings-terminal"),
        ("switcher-mixed-extraLarge-highContrast-dark.png", "switcher-mixed"),
        ("f12-minimum-resized-medium-light.txt", "f12-minimum-resized"),
        ("t-vi-dark.png", "t"),
        ("rail-overflow-dark.png", "rail-overflow"),
    ])
    func dropsVariantTokens(name: String, family: String) {
        #expect(ScreenFamily.family(of: name) == family)
    }

    @Test func variantsOfOneScreenShareAFamily() {
        let names = [
            "staged-kiteSky-medium-dark.png",
            "staged-paper-extraLarge-light.png",
            "staged-fern-small-dark.png",
        ]
        #expect(Set(names.map(ScreenFamily.family(of:))) == ["staged"])
    }

    @Test func nameMadeOfVariantsKeepsItsStem() {
        #expect(ScreenFamily.family(of: "light-dark.png") == "light-dark")
        #expect(ScreenFamily.family(of: "dark") == "dark")
    }
}

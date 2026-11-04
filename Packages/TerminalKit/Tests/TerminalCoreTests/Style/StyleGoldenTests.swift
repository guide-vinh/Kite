import Testing

/// SGR and background-colour erase golden tests; each fixture runs unsplit, byte at a time and split into two feeds
/// (`ScreenFixtureRunner`).
struct StyleGoldenTests {
    @Test(arguments: SGRFixtures.all)
    func selectGraphicRendition(fixture: ScreenFixture) {
        ScreenFixtureRunner.check(fixture)
    }

    @Test(arguments: BCEFixtures.all)
    func backgroundColorErase(fixture: ScreenFixture) {
        ScreenFixtureRunner.check(fixture)
    }
}

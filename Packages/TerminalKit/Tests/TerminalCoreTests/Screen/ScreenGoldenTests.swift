import Testing

/// Screen snapshot golden tests (spec "Test strategy" B). Each fixture runs unsplit, byte at a time and split
/// into two feeds; all runs must give the golden's bytes.
struct ScreenGoldenTests {
    @Test(arguments: PrintFixtures.all)
    func printPath(fixture: ScreenFixture) {
        ScreenFixtureRunner.check(fixture)
    }

    @Test(arguments: CursorFixtures.all)
    func cursorMovement(fixture: ScreenFixture) {
        ScreenFixtureRunner.check(fixture)
    }

    @Test(arguments: EditFixtures.all)
    func eraseInsertDelete(fixture: ScreenFixture) {
        ScreenFixtureRunner.check(fixture)
    }

    /// Every fixture name is a distinct golden file.
    @Test func fixtureNamesAreUnique() {
        let names = (PrintFixtures.all + CursorFixtures.all + EditFixtures.all).map(\.name)
        #expect(Set(names).count == names.count)
    }
}

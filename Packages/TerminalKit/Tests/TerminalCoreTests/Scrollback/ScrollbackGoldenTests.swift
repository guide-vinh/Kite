import Testing

/// Scrollback golden tests (snapshots include the scrollback); each fixture runs unsplit, byte at a time and split
/// into two feeds (`ScreenFixtureRunner`).
struct ScrollbackGoldenTests {
    @Test(arguments: ScrollbackFixtures.all)
    func scrollback(fixture: ScreenFixture) {
        ScreenFixtureRunner.check(fixture)
    }
}

import CoreGraphics
import Testing

/// TESTHOSTSCREEN: the kit's copy of the test-window rule: the largest screen after the primary one, centred at the
/// window's own size, else wholly outside every screen.
struct TestWindowScreenTests {
    static let primary = (frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
                          visible: CGRect(x: 0, y: 87, width: 1512, height: 862))
    static let large = (frame: CGRect(x: 1512, y: -34, width: 1920, height: 1080),
                        visible: CGRect(x: 1512, y: -34, width: 1920, height: 1050))
    static let window = CGRect(x: 0, y: 0, width: 640, height: 480)

    @Test func aWindowGoesToTheCentreOfTheOtherScreen() {
        let target = TestWindowScreen.targetFrame(for: Self.window, screens: [Self.primary, Self.large])
        #expect(target == CGRect(x: 2152, y: 251, width: 640, height: 480))
        #expect(!target.intersects(Self.primary.frame))
    }

    @Test func withThePrimaryScreenAloneAWindowGoesOffEveryScreen() {
        let target = TestWindowScreen.targetFrame(for: Self.window, screens: [Self.primary])
        #expect(target.size == Self.window.size)
        #expect(!target.intersects(Self.primary.frame))
    }
}

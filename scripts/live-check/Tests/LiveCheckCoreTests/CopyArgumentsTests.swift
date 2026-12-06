import LiveCheckCore
import Testing

/// The copy's live-check launch arguments keep every flag with its value: the valueless hook flag goes last, so the
/// screen's display id is never left alone on the command line (AppKit takes a lone argument as a file to open, and
/// the copy then opened no window at a launch with nothing to restore).
struct CopyArgumentsTests {
    @Test func hookFlagComesAfterTheScreenPair() {
        let arguments = CopyHook.copyArguments(screen: [CopyHook.screenArgument, "2"], hook: true)
        #expect(arguments == [CopyHook.screenArgument, "2", CopyHook.launchArgument])
    }

    @Test func everyValueFollowsItsFlag() {
        let arguments = LaunchArguments.build(
            appearance: .light,
            extra: CopyHook.copyArguments(screen: [CopyHook.screenArgument, "7"], hook: true)
        )
        // Walk the argument-domain pairs the way NSUserDefaults reads them: a flag takes the next item as its value.
        var index = 0
        var loneValues: [String] = []
        while index < arguments.count {
            if arguments[index].hasPrefix("-") {
                index += 2
            } else {
                loneValues.append(arguments[index])
                index += 1
            }
        }
        #expect(loneValues.isEmpty)
        #expect(arguments.last == CopyHook.launchArgument)
    }

    @Test func noScreenAndNoHookAddNothing() {
        #expect(CopyHook.copyArguments(screen: [], hook: false).isEmpty)
        #expect(CopyHook.copyArguments(screen: [], hook: true) == [CopyHook.launchArgument])
    }

    /// BOARDCLICK: background mode adds its flag before the hook's, which stays last.
    @Test func backgroundAddsItsFlagBeforeTheHook() {
        let arguments = CopyHook.copyArguments(screen: [CopyHook.screenArgument, "2"], hook: true, background: true)
        #expect(arguments == [CopyHook.screenArgument, "2", CopyHook.backgroundArgument, CopyHook.launchArgument])
        #expect(CopyHook.backgroundArgument == "-KiteLiveCheckBackground", "the app's LiveCheckHookPolicy name")
    }
}

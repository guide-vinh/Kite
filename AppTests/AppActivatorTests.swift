import Foundation
@testable import Kite
import Testing

/// AUDIT3 item 8: the test host never activates itself (its bundle id is Kite's, and a hosted quit question took the
/// front from the person's apps). Only the test-host case is run: activating for real is what must not happen here.
@MainActor
struct AppActivatorTests {
    @Test func theTestHostIsNeverActivated() {
        let environment = [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        #expect(AppActivator.isTestHost(environment))
        #expect(!AppActivator.activate(environment: environment))
        #expect(AppActivator.isTestHost(ProcessInfo.processInfo.environment), "this run is the test host")
        #expect(!AppActivator.activate(), "the default reads the process environment")
    }

    @Test func anyOtherRunIsNotTheTestHost() {
        #expect(!AppActivator.isTestHost([:]))
        #expect(!AppActivator.isTestHost([LaunchEnvironment.underTestKey: "0"]))
    }

    @Test func theBackgroundCopyIsNeverActivated() {
        let copy = "com.kite.app" + LiveCheckHookPolicy.copySuffix
        let background = [LiveCheckHookPolicy.backgroundArgument]
        #expect(LiveCheckHookPolicy.isBackgroundCopy(bundleID: copy, arguments: background))
        #expect(!LiveCheckHookPolicy.isBackgroundCopy(bundleID: "com.kite.app", arguments: background))
        #expect(!LiveCheckHookPolicy.isBackgroundCopy(bundleID: copy, arguments: [LiveCheckHookPolicy.launchArgument]))
    }
}

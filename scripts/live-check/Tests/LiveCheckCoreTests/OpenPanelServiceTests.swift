import LiveCheckCore
import Testing

/// HARNESS2: input for the open panel may go to the copy's own open-panel service instance, and only to it.
@Suite("Open panel service (HARNESS2)")
struct OpenPanelServiceTests {
    static let service = "/System/Library/Frameworks/AppKit.framework/Versions/C/XPCServices/"
        + "com.apple.appkit.xpc.openAndSavePanelService.xpc/Contents/MacOS/com.apple.appkit.xpc.openAndSavePanelService"

    @Test func theCopysOwnInstanceMatches() {
        #expect(OpenPanelServiceMatch.isCopysService(executablePath: Self.service, responsiblePID: 4242, copyPID: 4242))
    }

    @Test func anInstanceServingAnotherAppDoesNot() {
        #expect(!OpenPanelServiceMatch.isCopysService(executablePath: Self.service, responsiblePID: 77, copyPID: 4242))
        #expect(!OpenPanelServiceMatch.isCopysService(executablePath: Self.service, responsiblePID: nil, copyPID: 4242))
    }

    @Test func anotherExecutableDoesNotEvenWhenTheCopyIsResponsible() {
        let helper = "/Applications/KiteAgentCheck.app/Contents/MacOS/KiteAgentCheck"
        #expect(!OpenPanelServiceMatch.isCopysService(executablePath: helper, responsiblePID: 4242, copyPID: 4242))
        #expect(!OpenPanelServiceMatch.isCopysService(executablePath: nil, responsiblePID: 4242, copyPID: 4242))
        #expect(!OpenPanelServiceMatch.isCopysService(executablePath: Self.service, responsiblePID: 0, copyPID: 0))
    }

    @Test func goToFirstToTheCopyThenToTheService() {
        #expect(OpenPanelKeyTarget.goTo(send: 1, serviceFound: true) == .copy)
        #expect(OpenPanelKeyTarget.goTo(send: 2, serviceFound: true) == .panelService)
        #expect(OpenPanelKeyTarget.goTo(send: 3, serviceFound: true) == .panelService)
        #expect(OpenPanelKeyTarget.goTo(send: 2, serviceFound: false) == .copy)
    }

    @Test func returnGoesToTheServiceWhenFound() {
        #expect(OpenPanelKeyTarget.returnKey(serviceFound: true) == .panelService)
        #expect(OpenPanelKeyTarget.returnKey(serviceFound: false) == .copy)
    }

    @Test func onlyTheCopysOwnServiceReadsAsTheCopy() {
        let copy = "com.kite.app.agentcheck"
        let service = OpenPanelServiceMatch.bundleID
        #expect(OpenPanelServiceMatch.reading(bundleID: service, isCopysService: true, copyBundleID: copy) == copy)
        #expect(OpenPanelServiceMatch.reading(bundleID: service, isCopysService: false, copyBundleID: copy) == service)
        #expect(OpenPanelServiceMatch.reading(bundleID: "com.google.Chrome", isCopysService: true, copyBundleID: copy)
            == "com.google.Chrome")
    }
}

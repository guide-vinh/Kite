import Foundation
@testable import Kite

/// `HubTemplateWriting` in memory: whether the hub needs setup, and an optional failure.
actor FakeHubTemplateWriter: HubTemplateWriting {
    private var needsSetup: Bool
    private let failure: HubTemplateError?
    private(set) var writes: [URL] = []

    init(needsSetup: Bool = false, failure: HubTemplateError? = nil) {
        self.needsSetup = needsSetup
        self.failure = failure
    }

    func needsSetup(_ hub: URL) async -> Bool {
        needsSetup
    }

    func writeTemplate(into hub: URL) async throws(HubTemplateError) -> [String] {
        writes.append(hub)
        if let failure {
            throw failure
        }
        needsSetup = false
        return HubTemplateFile.allCases.map(\.destinationPath)
    }
}

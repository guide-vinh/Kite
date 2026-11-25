import CoreKit
import Foundation

/// `QuickLookPresenting` that records what it was asked to show (G11); the system panel never opens.
@MainActor
final class FakeQuickLookPresenter: QuickLookPresenting {
    struct Call: Equatable {
        let files: [URL]
        let index: Int
    }

    private(set) var calls: [Call] = []

    nonisolated init() {}

    func preview(_ files: [URL], at index: Int) {
        calls.append(Call(files: files, index: index))
    }
}

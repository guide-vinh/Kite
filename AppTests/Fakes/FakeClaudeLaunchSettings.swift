import CoreKit
import Foundation
import os

/// A `ClaudeLaunchSettingsProviding` that answers with a scripted file and records the folders it was asked for.
final class FakeClaudeLaunchSettings: ClaudeLaunchSettingsProviding {
    private struct State {
        var file: URL?
        var folders: [URL] = []
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    func setFile(_ file: URL?) {
        state.withLock { $0.file = file }
    }

    var folders: [URL] {
        state.withLock(\.folders)
    }

    func settingsFile(folder: URL, in _: ShellEnvironment) async -> URL? {
        state.withLock { state in
            state.folders.append(folder)
            return state.file
        }
    }
}

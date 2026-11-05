import CoreKit
import Foundation
@testable import TerminalKit

/// Records `onExit` calls and whether each ran on the main thread.
@MainActor
final class KiteExitRecorder {
    private(set) var statuses: [TerminalExitStatus] = []
    private(set) var calledOnMainThread: [Bool] = []

    func attach(to session: KiteTerminalSession) {
        session.onExit = { [weak self] status in
            self?.statuses.append(status)
            self?.calledOnMainThread.append(Thread.isMainThread)
        }
    }
}

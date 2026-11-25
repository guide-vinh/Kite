import Foundation

/// Turns SIGINT and SIGTERM into cancelling the run's task, so the run loop still reaches its cleanup.
@MainActor
final class SignalTrap {
    private var sources: [DispatchSourceSignal] = []

    init(onSignal: @escaping @MainActor (Int32) -> Void) {
        for number in [SIGINT, SIGTERM] {
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
            source.setEventHandler {
                MainActor.assumeIsolated { onSignal(number) }
            }
            source.resume()
            sources.append(source)
        }
    }

    func cancel() {
        for source in sources {
            source.cancel()
        }
        for number in [SIGINT, SIGTERM] {
            signal(number, SIG_DFL)
        }
        sources = []
    }
}

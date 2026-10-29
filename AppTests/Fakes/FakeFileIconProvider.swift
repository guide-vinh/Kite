import AppKit
@testable import Kite

/// `FileIconProviding` returning a distinct small image per call. Records the requested keys and whether each lookup
/// ran on the main thread; `hold()` makes lookups wait until `release()`.
actor FakeFileIconProvider: FileIconProviding {
    private(set) var requests: [FileIconKey] = []
    private(set) var ranOnMainThread: [Bool] = []
    private var isHolding = false
    private var held: [CheckedContinuation<Void, Never>] = []

    func hold() {
        isHolding = true
    }

    /// Lets every pending and future lookup return.
    func release() {
        isHolding = false
        let waiting = held
        held = []
        for continuation in waiting {
            continuation.resume()
        }
    }

    var heldCount: Int {
        held.count
    }

    func icon(for key: FileIconKey) async -> NSImage {
        requests.append(key)
        ranOnMainThread.append(pthread_main_np() != 0)
        if isHolding {
            await withCheckedContinuation { held.append($0) }
        }
        return NSImage(size: NSSize(width: 1, height: 1))
    }
}

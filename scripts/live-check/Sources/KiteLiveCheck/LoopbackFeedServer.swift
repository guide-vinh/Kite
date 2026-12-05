import Darwin
import Foundation

/// AR.sparkle (SPARKLEINSTALL): serves the local feed folder over `http` on 127.0.0.1 only (Sparkle refuses `file`
/// URLs: `SPUDownloader` takes `http` and `https` only). A `python3 -I -m http.server` child of the harness, bound to
/// the loopback address on a free port, its request log written into the feed folder; stopped by its own PID.
@MainActor
final class LoopbackFeedServer {
    static let host = "127.0.0.1"
    private let process = Process()
    private(set) var port: UInt16 = 0
    let requestLog: URL

    init(folder: URL) {
        requestLog = folder.appending(path: "requests.log")
    }

    /// Starts the server for `folder` with `python3` and waits until it accepts a connection.
    func start(folder: URL, python: URL, timeout: Duration) async throws {
        port = try Self.freePort()
        FileManager.default.createFile(atPath: requestLog.path, contents: nil)
        let log = try FileHandle(forWritingTo: requestLog)
        process.executableURL = python
        process.arguments = ["-I", "-m", "http.server", String(port), "--bind", Self.host, "--directory", folder.path]
        process.standardOutput = log
        process.standardError = log
        process.currentDirectoryURL = folder
        try process.run()
        let ready = try await Waiter.until(timeout: timeout) { Self.accepts(port: self.port) }
        guard ready else {
            stop()
            throw HarnessError.launchFailed("the loopback feed server did not listen on port \(port)")
        }
    }

    /// Ends the server (its own PID only).
    func stop() {
        if process.isRunning {
            process.terminate()
            process.waitUntilExit()
        }
    }

    /// The lines of the request log (`"GET /appcast.xml HTTP/1.1" 200 -`).
    func requests() -> [String] {
        // try?: a missing log means no request was served.
        let text = (try? String(contentsOf: requestLog, encoding: .utf8)) ?? ""
        return text.split(separator: "\n").map(String.init).filter { $0.contains("\"GET ") }
    }

    func url(_ path: String) -> URL? {
        URL(string: "http://\(Self.host):\(port)/\(path)")
    }

    private static func freePort() throws -> UInt16 {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { throw HarnessError.launchFailed("no socket for a free loopback port") }
        defer { close(fd) }
        var address = loopback(port: 0)
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        let bound = withUnsafeMutablePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(fd, $0, length) == 0 && getsockname(fd, $0, &length) == 0
            }
        }
        guard bound else { throw HarnessError.launchFailed("no free loopback port") }
        return UInt16(bigEndian: address.sin_port)
    }

    private static func accepts(port: UInt16) -> Bool {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return false }
        defer { close(fd) }
        var address = loopback(port: port)
        return withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) == 0
            }
        }
    }

    private static func loopback(port: UInt16) -> sockaddr_in {
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = port.bigEndian
        address.sin_addr = in_addr(s_addr: inet_addr(host))
        return address
    }
}

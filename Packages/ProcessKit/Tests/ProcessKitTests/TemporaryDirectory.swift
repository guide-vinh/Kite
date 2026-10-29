import Foundation

/// A unique temp directory for one test; removed by `remove()`.
struct TemporaryDirectory {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent("ProcessKitTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    @discardableResult
    func makeFile(_ name: String, executable: Bool, in subdirectory: String? = nil) throws -> URL {
        var directory = url
        if let subdirectory {
            directory = url.appendingPathComponent(subdirectory, isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        let file = directory.appendingPathComponent(name)
        try Data().write(to: file)
        let permissions: Int16 = executable ? 0o755 : 0o644
        try FileManager.default.setAttributes([.posixPermissions: permissions], ofItemAtPath: file.path)
        return file
    }

    func makeDirectory(_ name: String) throws -> URL {
        let directory = url.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    func remove() {
        // `try?` is deliberate: cleanup failure must not mask the test result; the OS purges temp dirs.
        try? FileManager.default.removeItem(at: url)
    }
}

import Testing

/// Parent suite for tests that touch real FSEvents or create many files. Serialized so the 50k-file
/// performance test never floods FSEvents while a watcher test is waiting for its events.
@Suite(.serialized)
enum FileSystemIntegrationTests {}

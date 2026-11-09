#if KITE_TERMINAL_RECORDER
    import CoreKit
    import Darwin
    import Foundation
    @testable import TerminalKit
    import Testing

    /// Where the recorder may write (brief T16 A3): the folder checks, the file name, and the exclusive, no-follow
    /// create. Recorder build only.
    @Suite("TerminalRecorder folder and file")
    struct TerminalRecorderFolderTests {
        private static let otherUser: uid_t = getuid() &+ 1
        /// 2026-11-06 07:08:09 UTC.
        private static let fixedDate = Date(timeIntervalSince1970: 1_793_948_889)

        @Test func unsetOrEmptyVariableIsRefused() {
            #expect(throws: TerminalRecorderError.directoryUnset) {
                try TerminalRecorderDirectory.resolve(TerminalRecorderConfiguration(environment: [:]))
            }
            #expect(throws: TerminalRecorderError.directoryUnset) {
                try TerminalRecorderDirectory.resolve(TerminalRecorderTestFolder.configuration(directory: ""))
            }
        }

        /// The environment builder strips the recorder's variables by prefix (Fix round 1 F1); the folder variable
        /// must keep that prefix, or it would reach the user's shell again.
        @Test func directoryVariableIsStrippedFromChildEnvironments() {
            #expect(TerminalRecorderConfiguration.directoryVariable
                .hasPrefix(TerminalEnvironmentKey.recorderVariablePrefix))
            let variables = TerminalEnvironmentBuilder.variables(
                shellVariables: [TerminalRecorderConfiguration.directoryVariable: "/Users/jane/recordings"],
                overrides: [:], locale: Locale(identifier: "en_US"),
                localeAvailability: POSIXLocaleAvailability { _ in true }
            )
            #expect(variables[TerminalRecorderConfiguration.directoryVariable] == nil)
        }

        @Test func missingFolderAndPlainFileAndSymlinkAreRefused() async throws {
            let directory = try await TerminalTestSupport.makeTemporaryDirectory()
            defer {
                try? FileManager.default.removeItem(at: directory)
            } // Best effort: a leftover temp dir is harmless.
            let file = directory.appending(path: "file")
            try Data().write(to: file)
            let link = directory.appending(path: "link")
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: directory)
            for path in [directory.appending(path: "missing"), file, link] {
                let configuration = TerminalRecorderTestFolder
                    .configuration(directory: path.path(percentEncoded: false))
                #expect(throws: TerminalRecorderError.notADirectory) {
                    try TerminalRecorderDirectory.resolve(configuration)
                }
            }
        }

        @Test func folderOfAnotherUserIsRefused() async throws {
            let directory = try await TerminalTestSupport.makeTemporaryDirectory()
            defer {
                try? FileManager.default.removeItem(at: directory)
            } // Best effort: a leftover temp dir is harmless.
            var configuration = TerminalRecorderTestFolder
                .configuration(directory: directory.path(percentEncoded: false))
            #expect(try TerminalRecorderDirectory.resolve(configuration).path(percentEncoded: false)
                == directory.path(percentEncoded: false))
            configuration.ownerID = Self.otherUser
            #expect(throws: TerminalRecorderError.notOwnedByUser) {
                try TerminalRecorderDirectory.resolve(configuration)
            }
        }

        @Test func fileNameIsUTCTimeAndPID() {
            #expect(TerminalRecorderFile.name(for: Self.fixedDate, pid: 4242) == "20261106-070809-4242.termrec")
            #expect(TerminalRecorderClock.dayUTC(Self.fixedDate) == "2026-11-06")
        }

        @Test func symlinkAtTheTargetNameIsRefused() async throws {
            let directory = try await TerminalTestSupport.makeTemporaryDirectory()
            defer {
                try? FileManager.default.removeItem(at: directory)
            } // Best effort: a leftover temp dir is harmless.
            let target = directory.appending(path: "target")
            try Data("keep".utf8).write(to: target)
            let name = "20261106-070809-1.termrec"
            try FileManager.default.createSymbolicLink(at: directory.appending(path: name), withDestinationURL: target)
            #expect(throws: TerminalRecorderError.callFailed(call: "open", code: EEXIST)) {
                try TerminalRecorderFile.create(named: name, in: directory)
            }
            #expect(try Data(contentsOf: target) == Data("keep".utf8))
        }

        @Test func createdFileIsOwnerReadWriteOnly() async throws {
            let directory = try await TerminalTestSupport.makeTemporaryDirectory()
            defer {
                try? FileManager.default.removeItem(at: directory)
            } // Best effort: a leftover temp dir is harmless.
            let file = try TerminalRecorderFile.create(named: "a.termrec", in: directory)
            try file.append(Array("x".utf8))
            #expect(file.close() == nil)
            let created = directory.appending(path: "a.termrec")
            #expect(TerminalRecorderTestFolder.permissions(of: created) == 0o600)
            #expect(throws: TerminalRecorderError.callFailed(call: "open", code: EEXIST)) {
                try TerminalRecorderFile.create(named: "a.termrec", in: directory)
            }
        }
    }
#endif

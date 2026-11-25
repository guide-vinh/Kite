import CoreKit
import Foundation
@testable import Kite
import os
import TerminalKit
import Testing

/// ⌘-clicked terminal file links reach the right window's editor (brief T12w B3): a line target opens the file at
/// that line and column (column 1 when none), no line selects it like a single click, an unknown project root does
/// nothing. Fakes only; nothing is opened.
@MainActor
struct TerminalEditorLinkRouterTests {
    private final class FakeWorkspace: TerminalLinkFileOpening {
        enum Call: Equatable {
            case open(URL, line: Int, column: Int, length: Int)
            case select(URL?)
        }

        private(set) var calls: [Call] = []

        func open(url: URL, line: Int, column: Int, length: Int) -> Task<Void, Never> {
            calls.append(.open(url, line: line, column: column, length: length))
            return Task {}
        }

        func select(_ url: URL?) -> Task<Void, Never> {
            calls.append(.select(url))
            return Task {}
        }

        private(set) var images: [TerminalImageRequest] = []

        func showTerminalImage(_ request: TerminalImageRequest) -> Task<Void, Never>? {
            images.append(request)
            return nil
        }
    }

    private final class FakeLookup: TerminalLinkWorkspaceLookup {
        var workspaces: [URL: FakeWorkspace] = [:]
        private(set) var requested: [URL] = []

        func terminalLinkWorkspace(for projectRoot: URL) -> (any TerminalLinkFileOpening)? {
            requested.append(projectRoot)
            return workspaces[projectRoot]
        }
    }

    private static let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private static let otherRoot = URL(filePath: "/other", directoryHint: .isDirectory)
    private static let file = URL(filePath: "/project/src/main.swift")

    private let lookup = FakeLookup()
    private let workspace = FakeWorkspace()
    private let router: TerminalEditorLinkRouter

    init() {
        lookup.workspaces[Self.root] = workspace
        router = TerminalEditorLinkRouter(logger: Logger(subsystem: "kite.tests", category: "TerminalEditorLinkRouter"))
        router.lookup = lookup
    }

    @Test func lineAndColumnOpenAtThatPosition() {
        let link = TerminalEditorLink(
            fileURL: Self.file, line: TerminalFileLine(line: 12, column: 3), projectRoot: Self.root
        )
        #expect(router.open(link) != nil)
        #expect(workspace.calls == [.open(Self.file, line: 12, column: 3, length: 0)])
        #expect(lookup.requested == [Self.root])
    }

    /// Brief 49 P3: a ⌘-clicked `path:line:col` from either engine arrives as a link with both numbers; the column is
    /// passed through unchanged.
    @Test func pathLocationColumnReachesTheEditor() {
        let link = TerminalEditorLink(
            fileURL: Self.file, line: TerminalFileLine(line: 120, column: 17), projectRoot: Self.root
        )
        router.open(link)
        #expect(workspace.calls == [.open(
            Self.file, line: 120, column: 17, length: TerminalEditorLinkRouter.selectionLength
        )])
    }

    @Test func lineWithoutAColumnOpensAtColumnOne() {
        let link = TerminalEditorLink(fileURL: Self.file, line: TerminalFileLine(line: 5), projectRoot: Self.root)
        router.open(link)
        #expect(workspace.calls == [.open(
            Self.file,
            line: 5,
            column: TerminalEditorLinkRouter.defaultColumn,
            length: 0
        )])
        #expect(TerminalEditorLinkRouter.defaultColumn == 1)
    }

    @Test func noLineSelectsTheFile() {
        let link = TerminalEditorLink(fileURL: Self.file, line: nil, projectRoot: Self.root)
        #expect(router.open(link) != nil)
        #expect(workspace.calls == [.select(Self.file)])
    }

    @Test func unknownProjectRootDoesNothing() {
        let link = TerminalEditorLink(fileURL: Self.file, line: TerminalFileLine(line: 1), projectRoot: Self.otherRoot)
        #expect(router.open(link) == nil)
        #expect(workspace.calls.isEmpty)
        #expect(lookup.requested == [Self.otherRoot])
    }

    @Test func withoutALookupNothingOpens() {
        let lonely = TerminalEditorLinkRouter(logger: Logger(subsystem: "kite.tests", category: "TerminalEditorLink"))
        let link = TerminalEditorLink(fileURL: Self.file, line: nil, projectRoot: Self.root)
        #expect(lonely.open(link) == nil)
        #expect(workspace.calls.isEmpty)
    }

    /// G11: a printed image path goes to its project's window, outside the project too; without a project or a window
    /// nothing happens.
    @Test func imageRequestsGoToTheProjectWindow() {
        let image = URL(filePath: "/tmp/renders/shot.png")
        let request = TerminalImageRequest(
            fileURL: image, fileExists: true, projectRoot: Self.root, sessionID: UUID(), action: .view
        )
        router.openImage(request)
        #expect(workspace.images == [request])
        router.openImage(TerminalImageRequest(
            fileURL: image, fileExists: true, projectRoot: Self.otherRoot, sessionID: UUID(), action: .view
        ))
        router.openImage(TerminalImageRequest(
            fileURL: image, fileExists: true, projectRoot: nil, sessionID: UUID(), action: .quickLook
        ))
        #expect(workspace.images == [request])
        #expect(workspace.calls.isEmpty, "never the editor")
    }

    /// The lookup is held weakly: the environment owns the registry.
    @Test func lookupIsHeldWeakly() {
        var transient: FakeLookup? = FakeLookup()
        let router = TerminalEditorLinkRouter(logger: Logger(subsystem: "kite.tests", category: "TerminalEditorLink"))
        router.lookup = transient
        transient = nil
        #expect(router.lookup == nil)
    }

    /// `TerminalConfigurationFactory` passes its project root into every configuration (Kite's link routing key).
    @Test func configurationFactorySetsTheProjectRoot() {
        let store = FakeSettingsStore()
        let appearance = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        let factory = TerminalConfigurationFactory(appearance: appearance, projectRoot: Self.root)
        let environment = ShellEnvironment(shell: nil, variables: [:], source: .loginShell)
        #expect(factory.configuration(for: environment).projectRoot == Self.root)
        let elsewhere = factory.configuration(for: environment, workingDirectory: Self.otherRoot)
        #expect(elsewhere.projectRoot == Self.root)
        #expect(elsewhere.workingDirectory == Self.otherRoot)
    }
}

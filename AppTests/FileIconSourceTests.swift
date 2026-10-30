import AppKit
import CoreKit
import Foundation
@testable import Kite
import Testing

struct FileIconSourceTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)

    @Test func treeRowsUseTheTypeForFilesTheFolderIconForFoldersAndSymbolsForLinks() {
        let file = root.appending(path: "Main.SWIFT")
        #expect(FileIconSource.treeItem(url: file, isDirectory: false, isPackage: false, isSymlink: false)
            == .icon(.type("swift")))
        #expect(FileIconSource.treeItem(url: root, isDirectory: true, isPackage: false, isSymlink: false)
            == .icon(.folder))
        #expect(FileIconSource.treeItem(url: file, isDirectory: false, isPackage: false, isSymlink: true)
            == .symlinkSymbol)
        #expect(FileIconSource.treeItem(url: root, isDirectory: true, isPackage: false, isSymlink: true)
            == .symlinkSymbol)
    }

    @Test func packagesUseTheirOwnIconByPath() {
        let package = root.appending(path: "Kite.xcodeproj", directoryHint: .isDirectory)
        let source = FileIconSource.treeItem(url: package, isDirectory: true, isPackage: true, isSymlink: false)
        #expect(source == .icon(.path("/project/Kite.xcodeproj/")))
    }

    @Test func getInfoUsesRealIconsForFoldersPackagesAndLinks() {
        #expect(FileIconSource.detailItem(url: root, isDirectory: true, isPackage: false, isSymlink: false)
            == .icon(.path("/project/")))
        let link = root.appending(path: "link")
        #expect(FileIconSource.detailItem(url: link, isDirectory: false, isPackage: false, isSymlink: true)
            == .icon(.path("/project/link")))
        let file = root.appending(path: "README.md")
        #expect(FileIconSource.detailItem(url: file, isDirectory: false, isPackage: false, isSymlink: false)
            == .icon(.type("md")))
    }

    @Test func fileTypeIsTheLowercasedExtensionOfTheLastComponent() {
        #expect(FileIconSource.fileType(ofName: "App/Views/Badge.Swift") == .type("swift"))
        #expect(FileIconSource.fileType(ofName: "Makefile") == .type(""))
        #expect(FileIconSource.fileType(ofName: "docs/notes.tar.gz") == .type("gz"))
        #expect(FileIconSource.fileType(ofName: ".gitignore") == .type(""))
    }

    @Test func fileDetailCarriesItsIcon() {
        let package = root.appending(path: "Tool.app", directoryHint: .isDirectory)
        let info = FileInfo(url: package, isDirectory: true, size: 0, modificationDate: nil, isPackage: true)
        #expect(FileDetail(info: info, home: URL(filePath: "/home/user")).icon == .icon(.path("/project/Tool.app/")))
    }
}

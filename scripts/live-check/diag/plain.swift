// DRAGCRASH, hosted only: a plain SwiftUI app with no Kite code, a list whose rows drag a file URL, as Kite's Files tree does.
import SwiftUI
final class Delegate: NSObject, NSApplicationDelegate {
    func application(_: NSApplication, open _: [URL]) {}
}
@main struct PlainApp: App {
    @NSApplicationDelegateAdaptor(Delegate.self) private var delegate
    private let folder: URL
    @State private var selection: String?
    init() {
        guard ProcessInfo.processInfo.environment["PLAIN_OK"] == "1" || FileManager.default.homeDirectoryForCurrentUser.lastPathComponent == "runner" else { exit(3) }
        folder = FileManager.default.temporaryDirectory.appending(path: "plain-rows")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for n in 10 ..< 30 { try? Data("t\(n)".utf8).write(to: folder.appending(path: "t\(n).txt")) }
    }
    var body: some Scene {
        Window("Plain", id: "plain") {
            HStack(spacing: 0) {
                List(selection: $selection) {
                    ForEach((10 ..< 30).map { "t\($0).txt" }, id: \.self) { name in
                        HStack { Text(name); Spacer() }.contentShape(Rectangle()).tag(name)
                            .onDrag { NSItemProvider(object: folder.appending(path: name) as NSURL) }
                    }
                }.listStyle(.sidebar).frame(width: 260)
                Color(nsColor: .textBackgroundColor)
            }.frame(minWidth: 900, minHeight: 560)
        }
    }
}

import Foundation

/// Path links on the SwiftTerm view: a ⌘-clicked path (brief 49 P3) is resolved and opened through the delegate
/// proxy, and the ⌘-hover (step 50 X4b, `KiteTerminalPathHover`) checks agent tool paths and bare paths against the
/// same project root and shell folder.
extension SwiftTermSession {
    func wirePathLinks(of view: KiteTerminalView) {
        view.onPathLocationClick = { [weak self] location in
            self?.delegateProxy.openPathLocation(location) { [weak self] in await self?.shellWorkingDirectory() }
        }
        view.onImagePathClick = { [weak self] image, action in
            self?.delegateProxy.openImagePath(image, action: action) { [weak self] in
                await self?.shellWorkingDirectory()
            }
        }
        view.pathHover.projectRoot = delegateProxy.projectRoot
        view.pathHover.shellFolder = { [weak self] in await self?.shellWorkingDirectory() }
    }
}

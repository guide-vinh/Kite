import Foundation

extension InputGate {
    /// Throws unless the element belongs to the copy (or to the copy's own open-panel service, HARNESS2). Not input:
    /// the Accessibility actions in `InputGate.swift` call it before they act.
    func requireCopy(_ element: AXElement) throws {
        guard let owner = element.pid,
              owner == pid || OpenPanelServiceLocator.isCopysService(owner, copy: pid)
        else {
            throw InputGateError
                .elementNotInCopy("element pid \(element.pid.map(String.init) ?? "unknown"), copy \(pid)")
        }
    }
}

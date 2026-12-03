import AppKit
@testable import Kite
import SwiftUI
import Testing

/// POL1 (ADR 2026-11-24): the audit does not judge the contrast of text under the frontmost popup card's scrim
/// (`ModalScrimCover`), and still judges every other text: no scrim, a scrim whose card is closing, text in the card,
/// text on the undimmed cutout, text outside the scrim.
@MainActor
struct ModalScrimCoverTests {
    private typealias Fixture = LayoutChecksTests
    static let scrim = CGRect(x: 0, y: 0, width: 400, height: 240)
    static let card = CGRect(x: 150, y: 120, width: 200, height: 80)
    static let cutout = CGRect(x: 10, y: 200, width: 60, height: 20)
    static let geometry = ModalScrimCover.Geometry(scrim: scrim, card: card, cutout: cutout)

    // MARK: Geometry

    @Test func textOutsideTheCardUnderTheScrimIsCovered() {
        #expect(ModalScrimCover.isUnderScrim(CGRect(x: 20, y: 20, width: 100, height: 16), Self.geometry))
        // A sliver beside the card's edge: the hint behind the card ("lder").
        #expect(ModalScrimCover.isUnderScrim(CGRect(x: 120, y: 130, width: 100, height: 16), Self.geometry))
    }

    @Test func textInTheCardOnTheCutoutOrOutsideTheScrimIsNotCovered() {
        #expect(!ModalScrimCover.isUnderScrim(CGRect(x: 160, y: 130, width: 100, height: 16), Self.geometry))
        #expect(!ModalScrimCover.isUnderScrim(CGRect(x: 20, y: 202, width: 40, height: 16), Self.geometry))
        #expect(!ModalScrimCover.isUnderScrim(CGRect(x: 420, y: 20, width: 40, height: 16), Self.geometry))
        #expect(!ModalScrimCover.isUnderScrim(.zero, Self.geometry))
    }

    /// The contrast check skips only the covered text; uncovered faint text is still found.
    @Test func onlyTheTextUnderTheScrimIsSkipped() {
        let under = Fixture.element(1, label: "Under the scrim", frame: CGRect(x: 20, y: 20, width: 100, height: 16))
        let inCard = Fixture.element(2, label: "In the card", frame: CGRect(x: 160, y: 130, width: 100, height: 16))
        let faint = { (_: CGRect) in
            TextContrastSample(background: RGBA(hex: 0xFFFFFF), text: RGBA(hex: 0xDDDDDD), textShare: 0.1)
        }
        let cover = ModalScrimCover(frontmost: Self.geometry)
        #expect(LayoutChecks.contrast([under, inCard], sample: faint, isCovered: cover.covers).map(\.label)
            == ["In the card"])
        let none = ModalScrimCover(frontmost: nil)
        #expect(LayoutChecks.contrast([under, inCard], sample: faint, isCovered: none.covers).count == 2)
    }

    // MARK: Hosted (SwiftUI text under a real scrim view)

    @Test(.tags(.rendering), .runsRendering, arguments: LayoutAuditHostedTests.appearances)
    func faintSwiftUITextUnderAnActiveScrimIsSkippedAndTheRestIsFound(_ appearance: String) async throws {
        let bare = try await faintLabels(scrims: [], appearance)
        let active = try await faintLabels(scrims: [true], appearance)
        let closing = try await faintLabels(scrims: [false], appearance)
        let both = Set([ScrimScene.beside, ScrimScene.inCard])
        #expect(Set(bare) == both, "\(bare)")
        #expect(active == [ScrimScene.inCard], "\(active)")
        #expect(Set(closing) == both, "\(closing)")
    }

    /// Two cards: the upper scrim counts while its card is presented, else the one below it.
    @Test func theFrontmostActiveScrimCounts() {
        let upper = frontmostCard(scrims: [true, true])
        let lower = frontmostCard(scrims: [true, false])
        #expect(upper?.width == ScrimScene.upperCard.width)
        #expect(lower?.width == ScrimScene.card.width)
        #expect(frontmostCard(scrims: [false, false]) == nil)
    }

    private func faintLabels(scrims: [Bool], _ appearance: String) async throws -> [String] {
        let window = window(scrims: scrims, appearance)
        defer { window.close() }
        let bitmap = try await SnapshotRenderer.capture(window)
        return LayoutAudit.audit(window, bitmap: bitmap).findings.filter { $0.kind == .contrast }.map(\.label)
    }

    private func frontmostCard(scrims: [Bool]) -> CGRect? {
        let window = window(scrims: scrims, "light")
        defer { window.close() }
        window.layoutIfNeeded()
        return ModalScrimCover(window: window).frontmost?.card
    }

    private func window(scrims: [Bool], _ appearance: String) -> NSWindow {
        let faint = LayoutFalseAlarmHostedTests.faintWhite[appearance] ?? 0
        return SnapshotRenderer.window(
            with: ScrimScene(faint: faint, scrims: scrims),
            appearance: LayoutAuditHostedTests.appearance(appearance),
            size: LayoutAuditHostedTests.windowSize
        )
    }
}

/// A faint text beside a white card holding another faint text, with a dimming scrim between them for each entry of
/// `scrims` (whether its card is presented); the second scrim's card is narrower.
private struct ScrimScene: View {
    static let beside = "Beside the card"
    static let inCard = "In the card"
    static let card = CGRect(x: 150, y: 120, width: 200, height: 80)
    static let upperCard = CGRect(x: 150, y: 120, width: 120, height: 80)
    static let besideOrigin = CGPoint(x: 20, y: 20)
    static let cardText = 0.82
    static let scrimOpacity = 0.6

    let faint: Double
    let scrims: [Bool]

    var body: some View {
        ZStack(alignment: .topLeading) {
            Text(Self.beside)
                .foregroundStyle(Color(white: faint))
                .padding(.leading, Self.besideOrigin.x)
                .padding(.top, Self.besideOrigin.y)
            ForEach(Array(scrims.enumerated()), id: \.offset) { index, isActive in
                Color.black.opacity(Self.scrimOpacity)
                    .overlay {
                        QuickOpenScrim(
                            dismiss: {}, behavior: .modal { isActive },
                            cardFrame: Self.holder(index == 0 ? Self.card : Self.upperCard)
                        )
                    }
            }
            Text(Self.inCard)
                .foregroundStyle(Color(white: Self.cardText))
                .frame(width: Self.card.width, height: Self.card.height)
                .background(Color.white)
                .padding(.leading, Self.card.minX)
                .padding(.top, Self.card.minY)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private static func holder(_ frame: CGRect) -> PopupCardFrameHolder {
        let holder = PopupCardFrameHolder()
        holder.frame = frame
        return holder
    }
}

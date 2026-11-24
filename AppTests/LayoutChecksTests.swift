import AppKit
import Testing

/// RV1-P1: the layout audit's pure checks on synthetic elements, each positive and negative, with the edge cases
/// (touching frames, containment, a scrolled child, a disabled label, large text at 3.0).
@MainActor
struct LayoutChecksTests {
    static let label = "Sửa commit cuối cùng của nhánh"
    static let bodySize = 13.0

    /// A synthetic element; `id` 0 is the content root.
    static func element(
        _ id: Int,
        parent: Int? = 0,
        role: NSAccessibility.Role = .staticText,
        label: String = label,
        frame: CGRect,
        source: LayoutElement.Source = .swiftUI,
        isEnabled: Bool = true,
        scrolled: Bool = false,
        visibleRect: CGRect? = nil,
        fontSize: Double? = nil,
        fontWeight: Double? = nil,
        fittingSize: CGSize? = nil
    ) -> LayoutElement {
        LayoutElement(
            id: id, parentID: parent, source: source, role: role.rawValue, label: label, frame: frame,
            isEnabled: isEnabled, isInScrollingAncestor: scrolled || visibleRect != nil, visibleRect: visibleRect,
            fontSize: fontSize, fontWeight: fontWeight,
            fittingSize: fittingSize, path: "Test > \(role.rawValue)"
        )
    }

    static var root: LayoutElement {
        element(0, parent: nil, role: .group, label: "", frame: CGRect(x: 0, y: 0, width: 400, height: 300))
    }

    /// The label's width on one line and its line height at the body size, in the system font.
    static var bodyMetrics: (width: Double, lineHeight: Double) {
        let font = NSFont.systemFont(ofSize: bodySize)
        let size = SwiftUITextMetrics.measure(label, font: font, width: nil)
        return (size.width, Double(NSLayoutManager().defaultLineHeight(for: font)))
    }

    // MARK: Truncated

    @Test func swiftUITextNarrowerThanItsLabelIsTruncated() throws {
        let metrics = Self.bodyMetrics
        let narrow = CGRect(x: 10, y: 10, width: (metrics.width * 0.6).rounded(), height: metrics.lineHeight)
        let findings = LayoutChecks.truncations([Self.root, Self.element(1, frame: narrow)])
        let finding = try #require(findings.first)
        #expect(findings.count == 1)
        #expect(finding.kind == .truncated)
        #expect(finding.measured >= metrics.width - LayoutAuditLimits.textFitTolerance)
        #expect(finding.limit == Double(narrow.width))
        #expect(finding.description.hasPrefix("truncated: AXStaticText \"\(Self.label)\" (Test > AXStaticText) needs "))
    }

    @Test func swiftUITextWithRoomIsNotTruncated() {
        let metrics = Self.bodyMetrics
        let roomy = CGRect(x: 10, y: 10, width: metrics.width.rounded(.up), height: metrics.lineHeight)
        #expect(LayoutChecks.truncations([Self.root, Self.element(1, frame: roomy)]).isEmpty)
    }

    @Test func wrappedTextThatFitsItsLinesIsNotTruncated() {
        let metrics = Self.bodyMetrics
        let twoLines = CGRect(x: 0, y: 0, width: (metrics.width * 0.7).rounded(), height: 2 * metrics.lineHeight)
        #expect(LayoutChecks.truncations([Self.element(1, frame: twoLines)]).isEmpty)
    }

    @Test func wrappedTextFarTooNarrowIsTruncated() {
        let metrics = Self.bodyMetrics
        let twoLines = CGRect(x: 0, y: 0, width: (metrics.width * 0.15).rounded(), height: 2 * metrics.lineHeight)
        #expect(LayoutChecks.truncations([Self.element(1, frame: twoLines)]).map(\.kind) == [.truncated])
    }

    @Test func appKitTextIsJudgedByItsCellsFittingSize() {
        let frame = CGRect(x: 0, y: 0, width: 100, height: 16)
        let tooWide = Self.element(1, frame: frame, source: .appKit, fittingSize: CGSize(width: 140, height: 16))
        let exact = Self.element(2, frame: frame, source: .appKit, fittingSize: CGSize(width: 100.5, height: 16))
        let tooTall = Self.element(3, frame: frame, source: .appKit, fittingSize: CGSize(width: 90, height: 32))
        let findings = LayoutChecks.truncations([tooWide, exact, tooTall])
        #expect(findings.map(\.measured) == [140, 32])
        #expect(findings.map(\.limit) == [100, 16])
    }

    @Test func textWithAKnownFontIsMeasuredInThatFont() {
        let metrics = Self.bodyMetrics
        let narrow = CGRect(x: 0, y: 0, width: (metrics.width * 0.8).rounded(), height: metrics.lineHeight)
        let roomy = CGRect(x: 0, y: 0, width: metrics.width.rounded(.up), height: metrics.lineHeight)
        let findings = LayoutChecks.truncations([
            Self.element(1, frame: narrow, source: .appKit, fontSize: Self.bodySize),
            Self.element(2, frame: roomy, source: .appKit, fontSize: Self.bodySize),
        ])
        #expect(findings.count == 1)
        #expect(findings.first?.limit == Double(narrow.width))
    }

    @Test func emptyLabelsAndControlsWithoutAFittingSizeAreNotJudged() {
        let tiny = CGRect(x: 0, y: 0, width: 4, height: 16)
        #expect(LayoutChecks.truncations([
            Self.element(1, label: "", frame: tiny),
            Self.element(2, role: .button, frame: tiny),
        ]).isEmpty)
    }

    // MARK: Overlap

    @Test func overlappingSiblingButtonsAreFound() throws {
        let findings = LayoutChecks.overlaps([
            Self.root,
            Self.element(1, role: .button, label: "Một", frame: CGRect(x: 10, y: 10, width: 60, height: 24)),
            Self.element(2, role: .button, label: "Hai", frame: CGRect(x: 40, y: 10, width: 60, height: 24)),
        ])
        let finding = try #require(findings.first)
        #expect(findings.count == 1)
        #expect(finding.kind == .overlap)
        #expect(finding.label == "Một")
        #expect(finding.detail == "overlaps AXButton \"Hai\" by 30×24 pt")
    }

    @Test func touchingSpacedOrNonSiblingFramesDoNotOverlap() {
        #expect(LayoutChecks.overlaps([
            Self.root,
            Self.element(1, role: .button, label: "A", frame: CGRect(x: 0, y: 0, width: 50, height: 24)),
            Self.element(2, role: .button, label: "B", frame: CGRect(x: 50, y: 0, width: 50, height: 24)),
            Self.element(3, role: .button, label: "C", frame: CGRect(x: 100.5, y: 0, width: 50, height: 24)),
            Self.element(4, parent: 9, role: .button, label: "D", frame: CGRect(x: 0, y: 0, width: 50, height: 24)),
        ]).isEmpty)
    }

    /// The inner control is more than `1 / nestedControlAreaRatio` of the outer one: not a nested control
    /// (`LayoutFalseAlarmTests` has the nested case, RV1-P4).
    @Test func containmentOfADifferentRoleIsNotAnOverlapButOfTheSameRoleIs() {
        let outer = CGRect(x: 0, y: 0, width: 200, height: 40)
        let inner = CGRect(x: 10, y: 5, width: 150, height: 30)
        let differentRoles = LayoutChecks.overlaps([
            Self.element(1, role: .button, label: "Row", frame: outer),
            Self.element(2, role: .checkBox, label: "On", frame: inner),
        ])
        let sameRole = LayoutChecks.overlaps([
            Self.element(1, role: .button, label: "Row", frame: outer),
            Self.element(2, role: .button, label: "On", frame: inner),
        ])
        #expect(differentRoles.isEmpty)
        #expect(sameRole.count == 1)
    }

    @Test func textsOverlapEachOtherButNotControls() {
        let frame = CGRect(x: 0, y: 0, width: 80, height: 16)
        let shifted = frame.offsetBy(dx: 20, dy: 4)
        #expect(LayoutChecks.overlaps([
            Self.element(1, label: "One", frame: frame), Self.element(2, label: "Two", frame: shifted),
        ]).count == 1)
        #expect(LayoutChecks.overlaps([
            Self.element(1, label: "One", frame: frame), Self.element(2, role: .button, label: "Go", frame: shifted),
        ]).isEmpty)
    }

    // MARK: Outside

    static let content = CGRect(x: 0, y: 28, width: 400, height: 272)

    @Test func anElementOutsideTheWindowsContentIsFound() throws {
        let findings = LayoutChecks.outOfBounds(
            [Self.root, Self.element(1, label: "Away", frame: CGRect(x: 380, y: 100, width: 60, height: 16))],
            contentRect: Self.content
        )
        let finding = try #require(findings.first)
        #expect(findings.count == 1)
        #expect(finding.measured == 40)
        #expect(finding.detail == "is 40 pt outside the window's content")
    }

    @Test func anElementInsideOrWithinToleranceIsNotOutside() {
        #expect(LayoutChecks.outOfBounds([
            Self.root,
            Self.element(1, label: "In", frame: CGRect(x: 10, y: 40, width: 60, height: 16)),
            Self.element(2, label: "Edge", frame: CGRect(x: 341, y: 40, width: 60, height: 16)),
        ], contentRect: Self.content).isEmpty)
    }

    @Test func aScrolledChildMayLieOutside() {
        let below = CGRect(x: 10, y: 400, width: 60, height: 16)
        #expect(LayoutChecks.outOfBounds(
            [Self.root, Self.element(1, label: "Row 40", frame: below, scrolled: true)], contentRect: Self.content
        ).isEmpty)
    }

    @Test func anElementOutsideItsFramedAncestorIsFound() {
        let group = Self.element(1, role: .group, label: "", frame: CGRect(x: 0, y: 40, width: 100, height: 40))
        let frameless = Self.element(2, parent: 1, role: .group, label: "", frame: .zero)
        let child = Self.element(
            3,
            parent: 2,
            role: .button,
            label: "Go",
            frame: CGRect(x: 90, y: 50, width: 40, height: 20)
        )
        let findings = LayoutChecks.outOfBounds([Self.root, group, frameless, child], contentRect: Self.content)
        #expect(findings.map(\.label) == ["Go"])
        #expect(findings.first?.detail == "is 30 pt outside its parent AXGroup \"\"")
    }

    // MARK: Contrast

    static let frame = CGRect(x: 10, y: 40, width: 80, height: 16)
    static let white = RGBA(hex: 0xFFFFFF)

    static func sample(_ text: RGBA) -> (CGRect) -> TextContrastSample? {
        { _ in TextContrastSample(background: white, text: text, textShare: 0.1) }
    }

    @Test func lowContrastTextIsFoundAndHighContrastIsNot() throws {
        let faint = LayoutChecks.contrast(
            [Self.element(1, frame: Self.frame)],
            sample: Self.sample(RGBA(hex: 0xCCCCCC))
        )
        let finding = try #require(faint.first)
        #expect(finding.kind == .contrast)
        #expect(finding.limit == WCAGContrast.text)
        #expect(finding.detail.hasPrefix("contrast 1.61, needs 4.50 (text #CCCCCC on #FFFFFF)"))
        #expect(LayoutChecks.contrast([Self.element(1, frame: Self.frame)], sample: Self.sample(RGBA(hex: 0x000000)))
            .isEmpty)
    }

    @Test func disabledTextAndUnjudgedFramesAreSkipped() {
        let disabled = Self.element(1, frame: Self.frame, isEnabled: false)
        #expect(LayoutChecks.contrast([disabled], sample: Self.sample(RGBA(hex: 0xEEEEEE))).isEmpty)
        #expect(LayoutChecks.contrast([Self.element(1, frame: Self.frame)], sample: { _ in nil }).isEmpty)
    }

    /// #949494 on white is 3.03: below 4.5, above 3.0.
    @Test func largeTextNeedsOnlyThree() {
        let grey = Self.sample(RGBA(hex: 0x949494))
        let regular = Self.element(1, frame: Self.frame, fontSize: Self.bodySize)
        let large = Self.element(2, frame: Self.frame, fontSize: 18)
        let boldFourteen = Self.element(3, frame: Self.frame, fontSize: 14, fontWeight: NSFont.Weight.bold.rawValue)
        let semiboldFourteen = Self.element(
            4, frame: Self.frame, fontSize: 14, fontWeight: NSFont.Weight.semibold.rawValue
        )
        let findings = LayoutChecks.contrast([regular, large, boldFourteen, semiboldFourteen], sample: grey)
        #expect(findings.map(\.limit) == [WCAGContrast.text, WCAGContrast.text])
        #expect(Set(findings.map(\.measured)).count == 1)
    }
}

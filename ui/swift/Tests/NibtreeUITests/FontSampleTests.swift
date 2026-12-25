import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// FontSample.svelte's line boxes and CSS's choice of a face for a weight.
@Suite("FontSample")
@MainActor
struct FontSampleTests {
    private func look(
        _ lines: [NSampleLine], _ change: (inout NFontSampleLook.Key) -> Void = { _ in }
    ) -> NFontSampleLook {
        var key = NFontSampleLook.Key(lines: lines, fontFamily: "Menlo")
        change(&key)
        return NFontSampleLook(key)
    }

    private func near(_ value: CGFloat, _ expected: CGFloat) -> Bool {
        abs(value - expected) < 0.02
    }

    private func hasScrollView(_ view: NSView) -> Bool {
        view is NSScrollView || view.subviews.contains { hasScrollView($0) }
    }

    private func hosted(_ text: String, width: Double) -> NSView {
        let sample = NFontSample(lines: [NSampleLine(text)], label: "Sample", fontFamily: "Menlo")
        let host = NSHostingView(rootView: sample.frame(width: width, height: 100, alignment: .topLeading))
        host.frame = CGRect(x: 0, y: 0, width: width, height: 100)
        host.layoutSubtreeIfNeeded()
        return host
    }

    @Test("editor lines use the sample line height")
    func editorLines() {
        #expect(near(look([NSampleLine("a")]) { $0.fontSize = 20 }.lineHeight, 20 * GMLineHeight.sample))
    }

    @Test("terminal lines are a multiple of the font's normal line")
    func terminalLines() {
        let normal = look([NSampleLine("a")]) { $0.variant = .terminal }.lineHeight
        let tall = look([NSampleLine("a")]) {
            $0.variant = .terminal
            $0.lineHeight = 1.5
        }.lineHeight
        #expect(normal == normal.rounded())
        #expect(near(tall, 1.5 * normal))
    }

    @Test("a line with no text is one blank line")
    func blankLine() {
        let sample = look([NSampleLine("a"), NSampleLine(), NSampleLine("b")])
        let edges = 2 * (GMFontSampleTokens.paddingY + NFontSampleLook.cssBorder)
        #expect(sample.lines.count == 3)
        #expect(near(sample.size.height, 3 * sample.lineHeight + edges))
    }

    @Test("parts and text share one line, and letter spacing widens every character")
    func widths() {
        let whole = look([NSampleLine("a1b2 fix")])
        let split = look([NSampleLine(" fix", parts: [NSamplePart("a1b2", dim: true)])])
        let spaced = look([NSampleLine("a1b2 fix")]) { $0.letterSpacing = 2 }
        #expect(near(split.size.width, whole.size.width))
        #expect(near(spaced.size.width, whole.size.width + 16))
    }

    @Test("a missing weight takes the face CSS picks")
    func nearestWeight() {
        #expect(NSampleFont.nearest([400, 700], to: 400) == 400)
        #expect(NSampleFont.nearest([400, 700], to: 500) == 400)
        #expect(NSampleFont.nearest([400, 700], to: 600) == 700)
        #expect(NSampleFont.nearest([400, 700], to: 300) == 400)
        #expect(NSampleFont.nearest([300, 500, 700], to: 400) == 500)
        #expect(NSampleFont.nearest([300, 700], to: 450) == 300)
        #expect(NSampleFont.nearest([400, 700], to: 900) == 700)
        #expect(NSampleFont.nearest([], to: 400) == nil)
    }

    @Test("a weight setting picks the family's face, and an unknown family falls to the next name")
    func faces() {
        let bold = NSampleFont.font(family: "\"No Such Font\", Menlo", size: 13, weight: 700, ligatures: true)
        let regular = NSampleFont.font(family: "Menlo", size: 13, weight: 400, ligatures: false)
        #expect(bold.fontName == "Menlo-Bold")
        #expect(regular.familyName == "Menlo")
        #expect(!regular.fontDescriptor.symbolicTraits.contains(.bold))
    }

    @Test("only a line wider than the box makes a scroll view")
    func scrolls() {
        #expect(!hasScrollView(hosted("short", width: 200)))
        #expect(hasScrollView(hosted(String(repeating: "wide ", count: 30), width: 200)))
    }
}

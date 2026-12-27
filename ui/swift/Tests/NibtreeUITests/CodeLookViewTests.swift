import AppKit
import NibtreeCode
import Testing

@testable import NibtreeUI

/// How the settings change the look of open editors. The font is one for the program, so a test puts its first one back
/// before it lets the main actor go.
@Suite("The look of code in a view", .serialized)
@MainActor
struct CodeLookViewTests {
    /// In a window, as in the app: alone, a text view has no visible part.
    private func shown(_ panes: [NCodePane]) -> NSWindow {
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 400, height: 200 * panes.count), styleMask: [.titled],
            backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        for (index, pane) in panes.enumerated() {
            pane.view.frame = CGRect(x: 0, y: 200 * index, width: 400, height: 200)
            window.contentView?.addSubview(pane.view)
        }
        window.contentView?.layoutSubtreeIfNeeded()
        return window
    }

    private func repaint(_ panes: [NCodePane]) {
        for pane in panes {
            pane.code.paint(Palette(themeId: "light", fallbackDark: false, fonts: NFontSettings.shared.version))
            pane.view.needsLayout = true
        }
        panes.first?.window?.contentView?.layoutSubtreeIfNeeded()
    }

    @Test("another size keeps the line at the top, the caret and Undo in every pane, and is no edit")
    func size() {
        defer { NTypography.use(codeFont: nil) }
        let document = NCodeDocument(String(repeating: "abc def\n", count: 300))
        let panes = [NCodePane(of: document), NCodePane(of: document)]
        let window = shown(panes)
        defer {
            panes.forEach { $0.close() }
            window.close()
        }
        var edits = 0
        panes[0].selection = 0..<0
        panes[0].code.insertText("x", replacementRange: NSRange(location: NSNotFound, length: 0))
        document.onedit = { edits += 1 }
        panes[0].show(top: 100)
        panes[1].show(top: 40)
        panes[1].selection = 330..<333
        let height = panes[0].code.lineBox(1).height
        NTypography.use(codeFont: nil, code: NCodeFont(size: 20, lineHeight: 2))
        repaint(panes)
        #expect(panes[0].code.lineBox(1).height > height)
        // What macOS laid out has the new rows too.
        let drawn = panes[0].code.layoutManager?.lineFragmentRect(forGlyphAt: 1, effectiveRange: nil).height
        #expect(drawn == panes[0].code.rowLine.height)
        #expect(abs((panes[0].topLine ?? 0) - 100) < 0.1)
        #expect(abs((panes[1].topLine ?? 0) - 40) < 0.1)
        #expect(panes[1].selection == 330..<333)
        #expect(edits == 0)
        panes[0].undo()
        #expect(document.text.hasPrefix("abc"))
    }

    @Test("weight, bold and ligatures are in the font, and the numbers follow the weight")
    func font() {
        defer { NTypography.use(codeFont: nil) }
        let usual = NCodePage.font(.plain)
        NTypography.use(codeFont: "Menlo", code: NCodeFont(size: 15, weight: 700))
        #expect(NCodePage.font(.plain).pointSize == 15)
        #expect(NCodePage.font(.plain).fontDescriptor.symbolicTraits.contains(.bold))
        #expect(!NCodePage.font(.plain, in: .view).fontDescriptor.symbolicTraits.contains(.bold))
        #expect(NTypography.nsFont(NCodeFont.numbers).fontDescriptor.symbolicTraits.contains(.bold))
        NTypography.use(codeFont: nil)
        #expect(NCodePage.font(.plain) == usual)
    }

    @Test("a tab is as wide as the text's own indentation, in a text that is open")
    func tabs() {
        let document = NCodeDocument("\ta")
        let pane = NCodePane(of: document)
        let window = shown([pane])
        defer {
            pane.close()
            window.close()
        }
        for size in [4, 8, 2] {
            document.indent = NCodeIndent(size: size, tabSize: size, usesTabs: true)
            let left = pane.code.caretBox(at: 1).minX - NCodeEditorLook.codeLeft
            #expect(abs(left - CGFloat(size) * NCodePage.advance) < 0.1)
        }
        document.make([NCodeDocument.Edit(0..<0, "ab")])
        // A tab right at a stop goes to the next one.
        let left = pane.code.caretBox(at: 3).minX - NCodeEditorLook.codeLeft
        #expect(abs(left - 4 * NCodePage.advance) < 0.1)
    }

    @Test("the last line can go to the top, and that room is not the end of the text")
    func pastEnd() {
        let pane = NCodePane(of: NCodeDocument(String(repeating: "a\n", count: 99) + "a"))
        let window = shown([pane])
        defer {
            pane.close()
            window.close()
        }
        pane.show(top: 99)
        #expect((pane.topLine ?? 99) < 98)
        var marks = NCodeMarks()
        marks.scrollsPastEnd = true
        pane.marks = marks
        pane.show(top: 99)
        #expect(abs((pane.topLine ?? 0) - 99) < 0.1)
        pane.showEnd()
        #expect((pane.topLine ?? 99) < 98 && pane.isAtEnd)
        pane.show(top: 0)
        #expect(!pane.isAtEnd)
    }

    @Test("the wheel with Cmd asks for another size, and nothing listens without it")
    func wheel() throws {
        let pane = NCodePane(of: NCodeDocument("a"))
        defer { pane.close() }
        // Only given to the view, never to the system.
        let turned = try #require(
            CGEvent(
                scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: 30, wheel2: 0, wheel3: 0))
        turned.flags = .maskCommand
        let event = try #require(NSEvent(cgEvent: turned))
        #expect(!pane.code.zoom(with: event))
        var asked: [Double] = []
        pane.onzoom = { distance, _ in asked.append(distance) }
        #expect(pane.code.zoom(with: event))
        #expect(asked.count == 1 && asked[0] < 0)
        turned.flags = []
        let plain = try #require(NSEvent(cgEvent: turned))
        #expect(!pane.code.zoom(with: plain))
    }

    @Test("the marks of a text with brackets, tabs and Arabic draw, wrapped or not")
    func marks() {
        let text = "\tf([1]);  \u{645}\u{631}  \u{628}\n\n" + String(repeating: "a ", count: 99)
        let pane = NCodePane(of: NCodeDocument(text))
        pane.document.store.language = .ts
        let window = shown([pane])
        defer {
            pane.close()
            window.close()
        }
        var marks = NCodeMarks()
        (marks.whitespace, marks.hasIndentGuides, marks.colorsBrackets) = (.all, true, true)
        (marks.rulerColumn, marks.matching) = (20, .word)
        pane.marks = marks
        for wraps in [false, true] {
            pane.code.wraps = wraps
            window.contentView?.layoutSubtreeIfNeeded()
            let view = pane.view
            if let picture = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                view.cacheDisplay(in: view.bounds, to: picture)
            }
            let setter = pane.code.layoutManager?.delegate as? NCodeEditorBracketSetter
            #expect(setter?.brackets.map(\.color) == [0, 1, 1, 0])
        }
        pane.marks = NCodeMarks()
        #expect(!(pane.code.layoutManager?.delegate is NCodeEditorBracketSetter))
    }

    // MARK: The caret

    @Test("each shape has the box and the parts of the web's", arguments: NCodeCursor.Shape.allCases)
    func shapes(shape: NCodeCursor.Shape) {
        var cursor = NCodeCursor()
        (cursor.shape, cursor.width, cursor.extraTop, cursor.extraBottom) = (shape, 4, 3, 1)
        let box = cursor.frame(x: 20, top: 10, height: 16, letter: 8, scale: 2)
        #expect(box.minY == 7 && box.height == 20)
        let isLine = shape == .line || shape == .lineThin
        #expect(box.width == (shape == .line ? 4 : shape == .lineThin ? 1 : 8))
        #expect(isLine ? box.midX == 20 : box.minX == 20)
        let (parts, share) = cursor.fills(in: box)
        #expect(share == (shape == .block ? 0.55 : 1))
        #expect(parts.allSatisfy { box.contains($0) })
        #expect(parts.count == (shape == .blockOutline ? 4 : 1))
    }

    @Test("every way to blink begins with a caret to be seen, and solid does not blink")
    func blinking() throws {
        var cursor = NCodeCursor()
        for blinking in NCodeCursor.Blinking.allCases {
            cursor.blinking = blinking
            let animation = cursor.animation(height: 16) as? CAKeyframeAnimation
            #expect((animation == nil) == (blinking == .solid))
            if let animation {
                #expect(animation.repeatCount == .infinity)
                #expect(animation.duration * (animation.autoreverses ? 2 : 1) == NCodeCursor.cycle)
                let first = animation.values?.first
                #expect(first as? Int == 1 || (first as? NSValue)?.caTransform3DValue.m22 == 1)
            }
        }
    }
}

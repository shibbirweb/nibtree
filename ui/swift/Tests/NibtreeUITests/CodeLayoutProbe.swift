import AppKit
import SwiftUI
import Testing

@testable import NibtreeUI

/// Measures the ways to lay out a long text, side by side. It checks nothing: its lines in the log decide which way
/// stays, and then it goes.
@Suite("Code layout probe", .serialized)
@MainActor
struct CodeLayoutProbe {
    private let clock = ContinuousClock()

    /// The lines the view goes to: 1500 and 3000, or 200 and 400 in a short text.
    private func marks(_ lineCount: Int) -> (Int, Int) { (min(1500, lineCount * 2 / 5), min(3000, lineCount * 4 / 5)) }

    /// Those two lines are long and the others short, so a picture shows which one is drawn.
    private func source(_ lineCount: Int, colored: Bool) -> String {
        let marks = marks(lineCount)
        return (0..<lineCount).map { index in
            let isMark = index == marks.0 || index == marks.1
            if colored {
                return isMark ? "const mark = \"MMMMMMMMMMMMMMMM\";" : "let a = \(index % 10); //"
            }
            return isMark ? "MMMMMMMMMMMMMMMMMMMMMMMM" : "a"
        }
        .joined(separator: "\n")
    }

    private func window(_ pane: NCodePane, _ language: NCodeLanguage) -> NSWindow {
        let host = NSHostingView(rootView: NCodeEditor(pane: pane, language: language, label: "Text"))
        host.sizingOptions = []
        host.frame = CGRect(x: 0, y: 0, width: 500, height: 200)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        pane.view.layoutSubtreeIfNeeded()
        return window
    }

    /// Other tests make editors while this one waits, so the switch is back at once.
    private func makePane(of source: String, _ way: NCodeLayoutWay) -> NCodePane {
        NCodeEditorText.nextWay = way
        defer { NCodeEditorText.nextWay = .placed }
        return NCodePane(of: NCodeDocument(source))
    }

    private func short(_ value: CGFloat) -> String { String(format: "%.2f", Double(value)) }

    /// How far each line is from where its number says. `asks`: macOS may lay out more to answer.
    private func rows(_ text: NCodeEditorText, asks: Bool) -> String {
        guard let manager = text.layoutManager else {
            return "no layout"
        }
        let height = NCodeEditorLook.line.height
        let last = text.lineCount - 1
        /// How far the row at one end of a line is from where it should be, and how high it is.
        func row(at place: Int, of line: Int) -> String {
            let glyph = manager.glyphIndexForCharacter(at: place)
            // Never asks for one that is not laid out, which might end the whole run.
            guard asks || glyph < manager.firstUnlaidGlyphIndex() else {
                return "none"
            }
            let row = manager.lineFragmentRect(
                forGlyphAt: glyph, effectiveRange: nil, withoutAdditionalLayout: !asks)
            return "\(short(row.minY - CGFloat(line) * height))/\(short(row.height))"
        }
        let found = [0, 1, 2, 10, 100, 200, 1000, 1500, last].filter { $0 <= last }.map { line -> String in
            let start = text.starts[line]
            let stop = line < last ? text.starts[line + 1] : text.storage.length
            return "\(line):\(row(at: start, of: line)),\(row(at: max(start, stop - 1), of: line))"
        }
        return found.joined(separator: " ")
    }

    private func state(_ text: NCodeEditorText) -> String {
        guard let manager = text.layoutManager, let container = text.textContainer else {
            return "no layout"
        }
        // The number of the first unit without a layout says how much is laid out.
        let unlaid = manager.firstUnlaidCharacterIndex()
        let used = manager.usedRect(for: container)
        return "unlaid \(unlaid) of \(text.storage.length), frame \(short(text.frame.width))x"
            + "\(short(text.frame.height)), used \(short(used.width))x\(short(used.height))"
    }

    private func look(_ pane: NCodePane) -> String {
        let text = pane.view.text
        let height = NCodeEditorLook.line.height
        let top = (text.visibleRect.minY - NCodeEditorLook.paddingY) / height
        return "view at line \(short(top)), topLine \(pane.topLine ?? -1), drawn \(text.drawnRows())"
    }

    private func waitForColors(_ text: NCodeEditorText) async throws {
        let plain = NCodeEditorStore.shade(text.palette.cgColor(.text))
        for _ in 0..<600 {
            let ink = text.storage.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor
            if let ink, ink != plain {
                return
            }
            try await Task.sleep(for: .milliseconds(50))
        }
        print("PROBE no colors came")
    }

    private func probe(_ way: NCodeLayoutWay, _ lineCount: Int, colored: Bool, ensures: Bool) async throws {
        let name = "PROBE \(way.rawValue) \(lineCount) \(colored ? "ts" : "plain")\(ensures ? " ensured" : "")"
        let words = source(lineCount, colored: colored)
        let (first, second) = marks(lineCount)
        let start = clock.now
        let pane = makePane(of: words, way)
        let made = clock.now - start
        let shown = window(pane, colored ? .ts : .plain)
        let opened = clock.now - start
        defer {
            shown.contentView = NSView()
            shown.close()
            pane.close()
        }
        let text = pane.view.text
        print("\(name) | made \(made), opened \(opened), \(state(text))")
        if ensures {
            print("\(name) | rows \(rows(text, asks: false))")
            print("\(name) | asked \(rows(text, asks: true)), \(state(text))")
            let time = clock.measure {
                if let container = text.textContainer {
                    text.layoutManager?.ensureLayout(for: container)
                }
            }
            print("\(name) | all in \(time): \(rows(text, asks: false)), \(state(text))")
        }
        let jump = clock.measure { pane.show(top: Double(first)) }
        print("\(name) | jump \(jump): \(look(pane))")
        if colored {
            try await waitForColors(text)
            print("\(name) | colors: \(look(pane)), \(state(text))")
        }
        print("\(name) | after \(rows(text, asks: false))")
        print("\(name) | after, asked \(rows(text, asks: true))")
        pane.show(top: Double(second))
        print("\(name) | second jump: \(look(pane))")
        // Two new lines at the start: the lines in view go down with their text.
        pane.document.make([NCodeDocument.Edit(0..<0, "b\nb\n")])
        pane.view.layoutSubtreeIfNeeded()
        print("\(name) | two lines above: \(look(pane)), \(state(text))")
        pane.document.make([NCodeDocument.Edit(0..<4, "")])
        pane.show(top: Double(first))
        print("\(name) | back: \(look(pane))")
        let key = clock.measure {
            for _ in 0..<20 {
                text.insertText("x", replacementRange: NSRange(location: 0, length: 0))
            }
        }
        print("\(name) | a key \(key / 20)")
    }

    @Test("the ways to lay out a long text")
    func ways() async throws {
        print("PROBE a line is \(NCodeEditorLook.line.height) high, its baseline at \(NCodeEditorLook.line.baseline)")
        for way in NCodeLayoutWay.allCases {
            try await probe(way, 500, colored: false, ensures: false)
            try await probe(way, 4000, colored: false, ensures: false)
            try await probe(way, 4000, colored: false, ensures: true)
            try await probe(way, 4000, colored: true, ensures: false)
        }
        for way in [NCodeLayoutWay.whole, .gaps, .placed] {
            try await probe(way, 14_000, colored: false, ensures: false)
        }
        try await probe(.placed, 14_000, colored: true, ensures: false)
    }

    /// Wrapped text needs a real layout in every way.
    @Test("wrapped text")
    func wrapped() async throws {
        let words = (0..<4000).map { "\($0) " + String(repeating: "word ", count: 30) }.joined(separator: "\n")
        for way in [NCodeLayoutWay.whole, .gaps] {
            let start = clock.now
            let pane = makePane(of: words, way)
            let host = NSHostingView(rootView: NCodeEditor(pane: pane, wrap: true, label: "Text"))
            host.sizingOptions = []
            host.frame = CGRect(x: 0, y: 0, width: 500, height: 200)
            let shown = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
            shown.isReleasedWhenClosed = false
            shown.contentView = host
            host.layoutSubtreeIfNeeded()
            pane.view.layoutSubtreeIfNeeded()
            let text = pane.view.text
            print("PROBE wrapped \(way.rawValue) | opened \(clock.now - start), \(state(text))")
            let jump = clock.measure { pane.show(top: 1500) }
            let box = text.lineBox(1500)
            print("PROBE wrapped \(way.rawValue) | jump \(jump), topLine \(pane.topLine ?? -1), line at"
                + " \(short(box.minY)), \(short(box.height)) high, view at \(short(text.visibleRect.minY))")
            let far = clock.measure { pane.show(top: 3900) }
            print("PROBE wrapped \(way.rawValue) | far \(far), topLine \(pane.topLine ?? -1), \(state(text))")
            shown.contentView = NSView()
            shown.close()
            pane.close()
        }
    }
}

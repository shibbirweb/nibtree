import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

extension Windowed {
    /// A used input: the caret at the pointer, a field that stays, and keys that belong to it.
    @Suite("Input in use", .timeLimit(.minutes(2)))
    @MainActor
    struct InputWindowTests {
        @MainActor
        @Observable
        final class Model {
            var text = "feature/login"
            var other = ""
        }

        private struct Form: View {
            @Bindable var model: Model

            var body: some View {
                VStack(spacing: 0) {
                    NInput(value: $model.text, width: .fill, label: "Branch")
                    NInput(value: $model.other, width: .fill, label: "Other")
                }
            }
        }

        /// The text's left edge in an input, and the middle of the first one's line.
        private let left = NInputLook.border + GMInputTokens.paddingX
        private let middle = GMInputTokens.height / 2

        private func width(_ text: String) -> CGFloat {
            NTextMetrics.width(of: text, font: NTypography.FontKey(GMTextStyles.body), kerning: 0)
        }

        private func fields(_ view: NSView?) -> [NInputBoxField] {
            guard let view else {
                return []
            }
            return (view as? NInputBoxField).map { [$0] } ?? view.subviews.flatMap { fields($0) }
        }

        @Test("the first press puts the caret at the pointer, and the field stays when the keyboard goes")
        func caret() async throws {
            let window = FrontWindow.showing(Form(model: Model()))
            defer { window.leave() }
            #expect(fields(window.contentView).isEmpty)
            try await window.press(CGPoint(x: left + width("feature") + 1, y: middle))
            #expect(window.editor?.selectedRange() == NSRange(location: 7, length: 0))
            window.makeFirstResponder(nil)
            try await window.settle()
            #expect(window.editor == nil)
            #expect(fields(window.contentView).count == 1)
        }

        @Test("a drag that starts with the first press selects")
        func drag() async throws {
            let window = FrontWindow.showing(Form(model: Model()))
            defer { window.leave() }
            try await window.press(
                CGPoint(x: left + width("feature") + 1, y: middle), CGPoint(x: left + width("feat") + 1, y: middle),
                CGPoint(x: left + 1, y: middle))
            #expect(window.editor?.selectedRange() == NSRange(location: 0, length: 7))
        }

        @Test("the text being typed is where the canvas draws it")
        func sameSpot() async throws {
            let window = FrontWindow.showing(Form(model: Model()))
            defer { window.leave() }
            try await window.press(CGPoint(x: left + 1, y: middle))
            let editor = try #require(window.editor)
            let content = try #require(window.contentView)
            let line = NInputLook(
                invalid: false, mono: false, width: .fill, placeholder: "", disabled: false, label: nil).line
            let scale = window.backingScaleFactor
            let baseline = (GMInputTokens.height - line.height) / 2 + (line.baseline * scale).rounded() / scale
            let screen = editor.firstRect(forCharacterRange: NSRange(location: 0, length: 1), actualRange: nil)
            let box = content.convert(window.convertFromScreen(screen), from: nil)
            let own = NInputMetrics.line(of: NTypography.nsFont(NTypography.FontKey(GMTextStyles.body)))
            #expect(abs(box.minX - left) < 0.01)
            #expect(abs(box.minY + own.baseline - baseline) < 0.51)
        }

        @Test("typing reaches the binding, and undo is the field's own")
        func undo() async throws {
            let model = Model()
            let window = FrontWindow.showing(Form(model: model))
            defer { window.leave() }
            try await window.press(CGPoint(x: left + width("feature") + 1, y: middle))
            let editor = try #require(window.editor)
            editor.insertText("s", replacementRange: NSRange(location: NSNotFound, length: 0))
            try await window.settle()
            #expect(model.text == "features/login")
            #expect(editor.undoManager !== window.undoManager)
            #expect(editor.allowsUndo)
            #expect(editor.undoManager?.canUndo == true)
            editor.undoManager?.undo()
            #expect(editor.string == "feature/login")
            try await window.settle()
            #expect(model.text == "feature/login")
        }

        @Test("look: undo in a plain field, and in one with an undo of its own")
        func undoLook() async throws {
            let window = FrontWindow.showing(Color.clear)
            defer { window.leave() }
            let none = NSRange(location: NSNotFound, length: 0)
            let plain = NSTextField(string: "feature/login")
            let own = NInputBoxField(frame: .zero)
            own.show("feature/login", font: .systemFont(ofSize: 13), color: .black)
            for (name, field) in [("plain", plain), ("own", own)] {
                for waits in [true, false] {
                    field.frame = CGRect(x: 0, y: 0, width: 200, height: 24)
                    window.contentView?.addSubview(field)
                    window.makeFirstResponder(field)
                    let editor = try #require(window.editor)
                    editor.setSelectedRange(NSRange(location: 7, length: 0))
                    editor.insertText("s", replacementRange: none)
                    if waits {
                        try await window.settle()
                    }
                    let manager = editor.undoManager
                    print("LOOK", name, waits, editor.string, manager?.groupingLevel ?? -1, manager?.canUndo ?? false)
                    manager?.undo()
                    print("LOOK", name, waits, editor.string, manager?.canUndo ?? false, manager?.canRedo ?? false)
                    manager?.undo()
                    print("LOOK", name, waits, editor.string)
                    window.makeFirstResponder(nil)
                    field.stringValue = "feature/login"
                }
            }
        }

        @Test("pasted lines become one")
        func lines() async throws {
            let model = Model()
            let window = FrontWindow.showing(Form(model: model))
            defer { window.leave() }
            try await window.press(CGPoint(x: left + 1, y: middle))
            window.editor?.selectAll(nil)
            window.editor?.insertText("one\ntwo", replacementRange: NSRange(location: NSNotFound, length: 0))
            try await window.settle()
            #expect(model.text == "one two")
        }

        @Test("Tab goes to the next input and selects its text")
        func tab() async throws {
            let model = Model()
            model.other = "main"
            let window = FrontWindow.showing(Form(model: model))
            defer { window.leave() }
            try await window.press(CGPoint(x: left + 1, y: middle))
            window.editor?.doCommand(by: #selector(NSResponder.insertTab(_:)))
            try await window.wait { window.editor?.string == "main" }
            #expect(window.editor?.string == "main")
            #expect(window.editor?.selectedRange() == NSRange(location: 0, length: 4))
        }

        @Test("autofocus gives it the keyboard when it shows")
        func autofocus() async throws {
            let window = FrontWindow.showing(NInput(value: .constant("main"), label: "Branch", autofocus: true))
            defer { window.leave() }
            try await window.wait { window.editor != nil }
            #expect(window.editor?.string == "main")
        }

        @Test("in a pick list the arrows move and Return picks, from the filter")
        func pickList() async throws {
            var picked: [String] = []
            let items = [NPickItem(value: "main", label: "main"), NPickItem(value: "dev", label: "develop")]
            let window = FrontWindow.showing(
                NPickList(items: items, label: "Branches", onPick: { picked.append($0) }))
            defer { window.leave() }
            try await window.press(CGPoint(x: left + 1, y: middle))
            window.editor?.doCommand(by: #selector(NSResponder.moveDown(_:)))
            try await window.settle()
            window.editor?.doCommand(by: #selector(NSResponder.insertNewline(_:)))
            #expect(picked == ["dev"])
        }

        @Test("a text area takes the press too, and Tab leaves it")
        func textArea() async throws {
            let model = Model()
            let window = FrontWindow.showing(
                VStack(spacing: 0) {
                    NTextArea(value: Bindable(model).text)
                    NInput(value: .constant("next"), label: "Next")
                })
            defer { window.leave() }
            let top = NInputLook.border + GMInputTokens.paddingY + 4
            try await window.press(CGPoint(x: left + width("feature") + 1, y: top))
            #expect(window.editor?.selectedRange() == NSRange(location: 7, length: 0))
            window.editor?.insertText("s", replacementRange: NSRange(location: NSNotFound, length: 0))
            try await window.settle()
            #expect(model.text == "features/login")
            window.editor?.doCommand(by: #selector(NSResponder.insertTab(_:)))
            try await window.wait { window.editor?.string == "next" }
            #expect(window.editor?.string == "next")
            #expect(model.text == "features/login")
        }
    }
}

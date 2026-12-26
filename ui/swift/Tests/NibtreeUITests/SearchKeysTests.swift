import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

extension Windowed {
    /// What a search field and a slider tell their owner, and what a row makes of the pointer.
    @Suite("Keys and drags for an owner", .timeLimit(.minutes(1)))
    @MainActor
    struct SearchKeysTests {
        @MainActor
        @Observable
        final class Model {
            var text = ""
            var size = 13.0
            var keys: [NFieldKey] = []
            var commits: [Double] = []
        }

        private struct Form: View {
            @Bindable var model: Model
            let uses: Bool

            var body: some View {
                NSearchField(value: $model.text, label: "Search", autofocus: true, size: .large)
                    .onKey { key in
                        model.keys.append(key)
                        return uses
                    }
            }
        }

        @Test("the owner hears the keys of a list, and keeps those it uses from the text")
        func keys() async throws {
            let model = Model()
            model.text = "main"
            let window = FrontWindow.showing(Form(model: model, uses: true))
            defer { window.leave() }
            try await window.wait { window.editor != nil }
            let editor = try #require(window.editor)
            for command in [
                #selector(NSResponder.moveUp(_:)), #selector(NSResponder.moveDown(_:)),
                #selector(NSResponder.scrollToBeginningOfDocument(_:)),
                #selector(NSResponder.scrollToEndOfDocument(_:)), #selector(NSResponder.insertNewline(_:)),
                #selector(NSResponder.deleteBackward(_:)), #selector(NSResponder.deleteToBeginningOfLine(_:)),
                #selector(NSResponder.deleteForward(_:)), #selector(NSResponder.moveLeft(_:)),
            ] {
                editor.doCommand(by: command)
            }
            #expect(model.keys.map(\.name) == [.up, .down, .home, .end, .enter, .backspace, .backspace, .delete])
            #expect(model.keys.map(\.command) == [false, false, false, false, false, false, true, false])
            #expect(model.text == "main")
            // Escape is the field's own: it clears.
            editor.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
            #expect(model.text.isEmpty)
            #expect(model.keys.count == 8)
        }

        @Test("a key the owner does not use still edits")
        func unused() async throws {
            let model = Model()
            model.text = "main"
            let window = FrontWindow.showing(Form(model: model, uses: false))
            defer { window.leave() }
            try await window.wait { window.editor != nil }
            window.editor?.setSelectedRange(NSRange(location: 4, length: 0))
            window.editor?.doCommand(by: #selector(NSResponder.deleteBackward(_:)))
            #expect(model.text == "mai")
        }

        @Test("a key with a modifier says so, and Ctrl with a letter is no key of a list")
        func modifiers() throws {
            let window = FrontWindow.showing(NText("a"))
            defer { window.leave() }
            let commandReturn = try window.key(36, "\r", .command)
            #expect(NFieldKey(Selector(("noop:")), event: commandReturn) == NFieldKey(.enter, command: true))
            let controlN = try window.key(45, "n", .control)
            #expect(NFieldKey(#selector(NSResponder.moveDown(_:)), event: controlN) == nil)
            let commandUp = try window.key(126, "\u{F700}", .command)
            #expect(
                NFieldKey(#selector(NSResponder.moveToBeginningOfDocument(_:)), event: commandUp)
                    == NFieldKey(.up, command: true))
        }

        private struct Slide: View {
            @Bindable var model: Model

            var body: some View {
                NSlider(value: $model.size, min: 10, max: 20, step: 0.5, label: "Size")
                    .onCommit { model.commits.append(model.size) }
            }
        }

        @Test("a slider commits once, at the end of its drag")
        func slider() async throws {
            let model = Model()
            let window = FrontWindow.showing(Slide(model: model))
            defer { window.leave() }
            try await window.press(CGPoint(x: 30, y: 10), CGPoint(x: 60, y: 10), CGPoint(x: 90, y: 10))
            #expect(model.commits == [model.size])
            #expect(model.size != 13)
        }

        @Test("a pointer that rests does not move, wherever the rows go")
        func rest() {
            let rest = NPointerRest()
            #expect(!rest.moved(to: CGPoint(x: 1, y: 1)))
            #expect(!rest.moved(to: CGPoint(x: 1, y: 1)))
            #expect(rest.moved(to: CGPoint(x: 1, y: 2)))
            #expect(!rest.moved(to: CGPoint(x: 1, y: 2)))
        }
    }
}
